#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Stage X6871 single-boot /lib/modules layer and generate initramfs.cpio.

Combines all 4 module sets (vendor_boot, vendor_dlkm, odm_dlkm, signed
system_dlkm) plus the x6871_dlkm_load.ko trigger into a single flat
/lib/modules/ tree, runs depmod against System.map, partitions second-stage
modules into:
  - x6871_batch.load       (Phase 1: immediate first-stage DLKM load)
  - x6871_post_vendor.load (Phase 2: firmware-dependent + downstream modules)
verifies 0 unresolved symbols and 0 CRC mismatches across the full closure,
and packs initramfs.cpio containing only lib/modules/*.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import os
import re
import shutil
import struct
import subprocess
import sys
from pathlib import Path

SIG_MAGIC = b"~Module signature appended~\n"

# Active X6871 DLKM modules (not already in vendor_boot) that call
# request_firmware*() during init/probe or are loaded on-demand after /vendor
# mounts (bt/gps). Any module that transitively depends on these is also
# placed in Phase 2 automatically.
STAGE2_SEEDS = {
    "connfem.ko",
    "conninfra.ko",
    "cfg80211.ko",
    "wlan_drv_gen4m_6895.ko",
    "bt_drv_6895.ko",
    "gps_pwr.ko",
    "gps_scp.ko",
    "gps_drv_dl_v050.ko",
    "fmradio_drv_connac2x.ko",
    "mali_kbase_mt6895_a16w.ko",
    "snd-soc-fs1599.ko",
    "apusys.ko",
    "leds-aw22xxx.ko",
}

# Active X6871 modules present in vendor_dlkm/modules.txt but loaded on-demand
# by vendor .rc scripts rather than vendor_dlkm/modules.load.
ONDEMAND_ACTIVE = [
    "bt_drv_6895.ko",
    "gps_pwr.ko",
    "gps_scp.ko",
    "gps_drv_dl_v050.ko",
]


def read_list(path: Path) -> list[str]:
    out = []
    for line in path.read_text().splitlines():
        s = line.strip()
        if s and not s.startswith("#"):
            out.append(os.path.basename(s))
    return out


def parse_elf_versions(ko_path: Path, data: bytes | None = None):
    """Return (exports: dict[sym, crc], imports: dict[sym, crc]) from a .ko."""
    if data is None:
        data = ko_path.read_bytes()
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        raise ValueError(f"not 64-bit LE ELF: {ko_path}")
    e_shoff = struct.unpack_from("<Q", data, 40)[0]
    e_shentsize, e_shnum, e_shstrndx = struct.unpack_from("<HHH", data, 58)
    secs = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        sh_name, sh_type, _, _, sh_offset, sh_size = struct.unpack_from(
            "<IIQQQQ", data, off
        )
        secs.append((sh_name, sh_type, sh_offset, sh_size))
    shstr_off = secs[e_shstrndx][2]

    def sec_name(idx):
        end = data.index(b"\x00", shstr_off + idx)
        return data[shstr_off + idx : end].decode("ascii", errors="replace")

    by_name = {sec_name(s[0]): s for s in secs}

    imports = {}
    if "__versions" in by_name:
        _, _, off, sz = by_name["__versions"]
        for pos in range(off, off + sz, 64):
            crc = struct.unpack_from("<Q", data, pos)[0] & 0xFFFFFFFF
            raw = data[pos + 8 : pos + 64]
            name = raw.split(b"\x00", 1)[0].decode("ascii", errors="replace")
            if name:
                imports[name] = crc

    if "__version_ext_names" in by_name and "__version_ext_crcs" in by_name:
        _, _, noff, nsz = by_name["__version_ext_names"]
        _, _, coff, csz = by_name["__version_ext_crcs"]
        payload = data[noff : noff + nsz].rstrip(b"\x00")
        entries = payload.split(b"\x00") if payload else []
        crcs = data[coff : coff + csz]
        if len(crcs) != 4 * len(entries):
            raise ValueError(f"invalid __version_ext table in {ko_path}")
        for raw_name, (crc,) in zip(entries, struct.iter_unpack("<I", crcs)):
            imports[raw_name.decode("ascii")] = crc & 0xFFFFFFFF

    exports = {}
    sym_sec = by_name.get(".symtab")
    str_sec = by_name.get(".strtab")
    if sym_sec and str_sec:
        _, _, soff, ssz = sym_sec
        _, _, stroff, _ = str_sec
        for pos in range(soff, soff + ssz, 24):
            st_name, st_info, st_other, st_shndx, st_value, st_size = (
                struct.unpack_from("<IBBHQQ", data, pos)
            )
            if st_shndx == 0:
                continue
            end = data.index(b"\x00", stroff + st_name)
            sname = data[stroff + st_name : end].decode(
                "ascii", errors="replace"
            )
            if not sname.startswith("__crc_"):
                continue
            sym = sname[6:]
            if st_shndx == 0xFFF1:  # SHN_ABS
                exports[sym] = st_value & 0xFFFFFFFF
            elif st_shndx < len(secs):
                _, _, kcr_off, kcr_sz = secs[st_shndx]
                if st_value + 4 <= kcr_sz:
                    exports[sym] = struct.unpack_from(
                        "<I", data, kcr_off + st_value
                    )[0]

    return exports, imports


def load_vmlinux_symvers(path: Path) -> dict[str, int]:
    out = {}
    for line in path.read_text().splitlines():
        parts = line.split("\t")
        if len(parts) >= 2:
            out[parts[1].strip()] = int(parts[0].strip(), 16) & 0xFFFFFFFF
    return out


def verify_closure(mod_dir: Path, vmlinux_symvers: Path, protected_kos: set[str]):
    known = load_vmlinux_symvers(vmlinux_symvers)
    all_imports = {}
    missing_sig = []

    for ko in sorted(mod_dir.glob("*.ko")):
        raw = ko.read_bytes()
        if ko.name in protected_kos and not raw.endswith(SIG_MAGIC):
            missing_sig.append(ko.name)
        exports, imports = parse_elf_versions(ko, raw)
        for sym, crc in exports.items():
            known[sym] = crc
        all_imports[ko.name] = imports

    if missing_sig:
        sys.exit(
            f"ERROR: protected GKI modules missing signature trailer: {missing_sig}"
        )

    unresolved = []
    mismatches = []
    for name, imports in sorted(all_imports.items()):
        for sym, crc in sorted(imports.items()):
            if sym not in known:
                unresolved.append((name, sym))
            elif known[sym] != crc:
                mismatches.append((name, sym, crc, known[sym]))

    if unresolved or mismatches:
        for n, s in unresolved[:20]:
            print(f"ERROR: unresolved symbol {s} in {n}", file=sys.stderr)
        for n, s, got, exp in mismatches[:20]:
            print(
                f"ERROR: CRC mismatch {s} in {n}: got=0x{got:08x} exp=0x{exp:08x}",
                file=sys.stderr,
            )
        sys.exit(
            f"ERROR: symbol verification failed (unresolved={len(unresolved)}, crc_mismatch={len(mismatches)})"
        )
    print(
        f"[stage-single] symbol & CRC verification PASS ({len(all_imports)} .ko, {len(known)} symbols, 0 unresolved, 0 CRC mismatch)"
    )


def topo_sort(targets: list[str], deps: dict[str, list[str]], allowed: set[str]) -> list[str]:
    visited = set()
    visiting = set()
    order = []

    def dfs(m: str):
        if m in visited or m not in allowed:
            return
        if m in visiting:
            raise RuntimeError(f"dependency cycle involving {m}")
        visiting.add(m)
        for d in deps.get(m, []):
            dfs(d)
        visiting.remove(m)
        visited.add(m)
        order.append(m)

    for t in targets:
        dfs(t)
    return order


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--staging", required=True)
    ap.add_argument("--system-dlkm-dir", required=True)
    ap.add_argument("--system-dlkm-load", required=True)
    ap.add_argument("--trigger-ko", required=True)
    ap.add_argument("--system-map", required=True)
    ap.add_argument("--vmlinux-symvers", required=True)
    ap.add_argument("--common-dir", required=True)
    ap.add_argument("--manifest-root", required=True)
    ap.add_argument("--work-dir", required=True)
    ap.add_argument("--out-cpio", required=True)
    ap.add_argument("--strip", default="llvm-strip")
    ap.add_argument("--depmod", default="depmod")
    ap.add_argument("--kbuild-dir", default="")
    ap.add_argument("--keep-unused", action="store_true")
    args = ap.parse_args()

    staging = Path(args.staging).resolve()
    sys_dir = Path(args.system_dlkm_dir).resolve()
    sys_load = Path(args.system_dlkm_load).resolve()
    trigger_ko = Path(args.trigger_ko).resolve()
    system_map = Path(args.system_map).resolve()
    vmlinux_symvers = Path(args.vmlinux_symvers).resolve()
    common_dir = Path(args.common_dir).resolve()
    manifest = Path(args.manifest_root).resolve()
    work = Path(args.work_dir).resolve()
    out_cpio = Path(args.out_cpio).resolve()

    kver = staging.name
    if work.exists():
        shutil.rmtree(work)
    rd_root = work / "rd"
    mod_dir = rd_root / "lib" / "modules"
    mod_dir.mkdir(parents=True)

    # Determine protected GKI modules from common/bazel/modules_private.bzl
    mods_bzl = (common_dir / "bazel" / "modules_private.bzl").read_text()
    all_gki_ko = {os.path.basename(m) for m in re.findall(r'"([^"]+\.ko)"', mods_bzl)}
    m_unprot = re.search(
        r"_COMMON_UNPROTECTED_MODULES_LIST\s*=\s*\[([^\]]*)\]", mods_bzl, re.S
    )
    unprot_ko = (
        {os.path.basename(m) for m in re.findall(r'"([^"]+\.ko)"', m_unprot.group(1))}
        if m_unprot
        else {"zram.ko", "zsmalloc.ko"}
    )
    protected_gki = all_gki_ko - unprot_ko

    # Index OOT/customer staging .ko (prefer kernel/ over extra/ for mtk-socinfo.ko)
    stg_kos: dict[str, Path] = {}
    for p in sorted(staging.rglob("*.ko")):
        if p.name not in stg_kos or "/kernel/" in str(p):
            stg_kos[p.name] = p

    # Index signed system_dlkm .ko (NEVER strip these)
    sys_kos: dict[str, Path] = {}
    for p in sorted(sys_dir.rglob("*.ko")):
        sys_kos[p.name] = p

    vb_list = read_list(manifest / "tools" / "recovery-modules-6.18.txt")
    vd_list = read_list(manifest / "tools" / "dlkm" / "vendor_dlkm" / "modules.txt")
    od_list = read_list(manifest / "tools" / "dlkm" / "odm_dlkm" / "modules.txt")

    staged: dict[str, str] = {}
    to_strip: list[Path] = []

    def stage_one(name: str, src: Path, source_tag: str, strip: bool):
        if name in staged:
            return
        dst = mod_dir / name
        shutil.copy2(src, dst)
        if strip:
            to_strip.append(dst)
        staged[name] = source_tag

    # 1. Signed system_dlkm first (never strip; keeps valid PKCS#7 signatures)
    for name, src in sorted(sys_kos.items()):
        stage_one(name, src, "system_dlkm", strip=False)

    # 2. vendor_boot, vendor_dlkm, odm_dlkm (stripped in parallel batches)
    for tag, mlist in (
        ("vendor_boot", vb_list),
        ("vendor_dlkm", vd_list),
        ("odm_dlkm", od_list),
    ):
        for name in mlist:
            if name in staged:
                continue
            if name not in stg_kos:
                sys.exit(f"ERROR: {tag} module missing from staging: {name}")
            stage_one(name, stg_kos[name], tag, strip=True)

    # 3. Trigger module
    if not trigger_ko.is_file():
        sys.exit(f"ERROR: trigger module not found: {trigger_ko}")
    stage_one(trigger_ko.name, trigger_ko, "trigger", strip=True)

    # Strip OOT modules in parallel batches (avoids ~480 serial fork/execs).
    if to_strip:
        chunk_size = 32
        chunks = [
            to_strip[i : i + chunk_size]
            for i in range(0, len(to_strip), chunk_size)
        ]
        workers = min(len(chunks), max(1, os.cpu_count() or 1))
        with ThreadPoolExecutor(max_workers=workers) as ex:
            futs = [
                ex.submit(
                    subprocess.run,
                    [args.strip, "--strip-debug", *(str(p) for p in chunk)],
                    check=True,
                )
                for chunk in chunks
            ]
            for fut in futs:
                fut.result()

    # 4. Run depmod on combined flat set
    kbuild_dir = Path(args.kbuild_dir).resolve() if args.kbuild_dir else None

    def run_depmod(mod_names: list[str]) -> tuple[dict[str, list[str]], list[str], Path]:
        dep_root = work / "dep"
        if dep_root.exists():
            shutil.rmtree(dep_root)
        dep_mod = dep_root / "lib" / "modules" / kver
        dep_mod.mkdir(parents=True)
        for aux in ("modules.order", "modules.builtin", "modules.builtin.modinfo"):
            src_aux = kbuild_dir / aux if kbuild_dir else None
            if src_aux and src_aux.is_file():
                os.symlink(src_aux, dep_mod / aux)
            else:
                (dep_mod / aux).write_bytes(b"")
        for name in sorted(mod_names):
            os.symlink(mod_dir / name, dep_mod / name)
        subprocess.run(
            [args.depmod, "-b", str(dep_root), "-F", str(system_map), kver],
            check=True,
        )
        out_deps: dict[str, list[str]] = {}
        out_lines: list[str] = []
        for line in (dep_mod / "modules.dep").read_text().splitlines():
            if ":" not in line:
                continue
            lhs, rhs = line.split(":", 1)
            m = os.path.basename(lhs.strip())
            ds = [os.path.basename(x) for x in rhs.split() if x.strip()]
            out_deps[m] = ds
            rhs_str = " ".join(f"/lib/modules/{d}" for d in ds)
            out_lines.append(
                f"/lib/modules/{m}: {rhs_str}" if rhs_str else f"/lib/modules/{m}:"
            )
        return out_deps, out_lines, dep_mod

    deps, dep_lines, dep_mod = run_depmod(list(staged))

    # 5. Build modules.load & modules.load.recovery
    first_load = read_list(manifest / "tools" / "modules.load-6.18")
    rec_load = read_list(manifest / "tools" / "modules.load.recovery-6.18")
    for name in first_load + rec_load:
        if name not in staged:
            sys.exit(f"ERROR: first-stage/recovery load entry not staged: {name}")

    (mod_dir / "modules.load").write_text(
        "\n".join(first_load + [trigger_ko.name]) + "\n"
    )
    (mod_dir / "modules.load.recovery").write_text("\n".join(rec_load) + "\n")

    # Compute first-stage and recovery transitive closures
    def expand_closure(roots: list[str]) -> set[str]:
        seen = set()
        stk = list(roots)
        while stk:
            cur = stk.pop()
            if cur not in seen:
                seen.add(cur)
                stk.extend(deps.get(cur, []))
        return seen

    first_closure = expand_closure(first_load)
    rec_closure = expand_closure(rec_load)

    # Collect second-stage targets (system_dlkm + odm_dlkm + vendor_dlkm + active on-demand)
    dlkm_targets = []
    seen_t = set()
    for src_list in (
        read_list(sys_load),
        read_list(manifest / "tools" / "dlkm" / "odm_dlkm" / "modules.load"),
        read_list(manifest / "tools" / "dlkm" / "vendor_dlkm" / "modules.load"),
        ONDEMAND_ACTIVE,
    ):
        for m in src_list:
            if m in staged and m not in first_closure and m not in seen_t:
                seen_t.add(m)
                dlkm_targets.append(m)

    # Expand transitive dependency closure of dlkm_targets (excluding first_closure)
    dlkm_universe = set()
    stack = list(dlkm_targets)
    while stack:
        m = stack.pop()
        if m not in first_closure and m not in dlkm_universe:
            dlkm_universe.add(m)
            stack.extend(deps.get(m, []))

    # Partition into Stage 2 (firmware-dependent seeds + any downstream module
    # that transitively depends on them) vs Stage 1 (everything else).
    stage2_set = {m for m in STAGE2_SEEDS if m in dlkm_universe}
    changed = True
    while changed:
        changed = False
        for m in dlkm_universe:
            if m in stage2_set:
                continue
            if any(d in stage2_set for d in deps.get(m, [])):
                stage2_set.add(m)
                changed = True

    stage1_set = dlkm_universe - stage2_set

    # Topological order for Stage 1 and Stage 2
    stage1_seeds = [m for m in dlkm_targets if m in stage1_set] + sorted(
        stage1_set - set(dlkm_targets)
    )
    stage1_order = topo_sort(stage1_seeds, deps, stage1_set)

    stage2_seeds = [m for m in dlkm_targets if m in stage2_set] + sorted(
        stage2_set - set(dlkm_targets)
    )
    stage2_order = topo_sort(stage2_seeds, deps, stage2_set)

    # Sanity check: no Stage 1 module may depend on any Stage 2 module
    for m in stage1_order:
        bad_deps = [d for d in deps.get(m, []) if d in stage2_set]
        if bad_deps:
            sys.exit(f"ERROR: Stage 1 module {m} depends on Stage 2: {bad_deps}")

    (mod_dir / "x6871_batch.load").write_text("\n".join(stage1_order) + "\n")
    (mod_dir / "x6871_post_vendor.load").write_text("\n".join(stage2_order) + "\n")

    # Prune modules unreachable from any load list (initramfs /lib/modules is
    # discarded after switch_root, so unreferenced .ko such as KUnit tests can
    # never be loaded at runtime).
    pruned_count = 0
    pruned_bytes = 0
    if not args.keep_unused:
        reachable = first_closure | rec_closure | dlkm_universe | {trigger_ko.name}
        unreachable = sorted(set(staged) - reachable)
        for name in unreachable:
            p = mod_dir / name
            pruned_bytes += p.stat().st_size
            p.unlink()
            del staged[name]
            pruned_count += 1
        if pruned_count:
            deps, dep_lines, dep_mod = run_depmod(list(staged))

    (mod_dir / "modules.dep").write_text("\n".join(dep_lines) + "\n")
    shutil.copy2(dep_mod / "modules.alias", mod_dir / "modules.alias")
    shutil.copy2(dep_mod / "modules.softdep", mod_dir / "modules.softdep")

    # 6. Verify all symbols, CRCs, and protected GKI signatures
    verify_closure(mod_dir, vmlinux_symvers, protected_gki & set(staged))

    # 7. Pack initramfs.cpio (lib/modules/* only)
    out_cpio.parent.mkdir(parents=True, exist_ok=True)
    entries = []
    for p in sorted(rd_root.rglob("*")):
        entries.append(str(p.relative_to(rd_root)))
    proc = subprocess.run(
        ["cpio", "-o", "-H", "newc", "-R", "0:0", "--quiet"],
        input=("\n".join(entries) + "\n").encode(),
        stdout=subprocess.PIPE,
        cwd=str(rd_root),
        check=True,
    )
    out_cpio.write_bytes(proc.stdout)

    stage2_bytes = sum((mod_dir / m).stat().st_size for m in stage2_order)
    print(
        f"[stage-single] total staged .ko     : {len(staged)}"
        + (
            f" (pruned {pruned_count} unused, {pruned_bytes / 1048576:.2f} MiB raw)"
            if pruned_count
            else ""
        )
    )
    print(f"[stage-single] first-stage load     : {len(first_load)} (+1 trigger)")
    print(f"[stage-single] recovery load        : {len(rec_load)} (no trigger)")
    print(f"[stage-single] Phase 1 batch load   : {len(stage1_order)}")
    print(
        f"[stage-single] Phase 2 post-vendor  : {len(stage2_order)} ({stage2_bytes / 1048576:.2f} MiB stash)"
    )
    print(f"[stage-single] Phase 2 modules      : {', '.join(stage2_order)}")
    print(
        f"[stage-single] initramfs.cpio       : {out_cpio} ({out_cpio.stat().st_size / 1048576:.2f} MiB raw)"
    )


if __name__ == "__main__":
    main()
