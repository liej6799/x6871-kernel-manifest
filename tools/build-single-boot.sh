#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Build an opt-in self-contained single boot.img for X6871 (MT6895, 6.18-lts).
#
# Usage:
#   ./tools/build-single-boot.sh
#   ./tools/build-single-boot.sh --out "$HOME/x6871-out/boot-single-6.18-lts-rama982.img"
#   ./tools/build-single-boot.sh --with-kernelsu --verify
#   ./tools/build-single-boot.sh --kernelsu-ramdisk "$HOME/x6871-ref/kernelsu-ramdisk-6.18.lz4"
#   ./tools/build-single-boot.sh --repack-only --with-kernelsu
#   ./tools/build-single-boot.sh --ws "$HOME/x6871-6.18/ws" --out-dir "$HOME/x6871-6.18/ws/out_bazel_6.18_lts"
#
# Default LOCALVERSION_SUFFIX is -rama982; override with --suffix or the
# LOCALVERSION_SUFFIX environment variable. Pass --verify to run
# verify-kmi-abi.py --strict-vermagic --single-boot-dir after packing.
# Pass --use-built-abi with --verify for a self-contained custom kernel ABI.
# Pass --with-kernelsu (uses $KERNELSU_RAMDISK or
# $HOME/x6871-ref/kernelsu-ramdisk-6.18.lz4) or --kernelsu-ramdisk <path> to
# also emit a <out>-kernelsu.img variant from the same Image.lz4 without
# relinking vmlinux.
#
# Prerequisites:
#   Both `./build.sh user` and `./build.sh gki` must already have succeeded in
#   the target 6.18-lts workspace (`out_bazel_6.18_lts`). This script never modifies
#   `$WS/common` or any Kleaf build outputs; it uses an isolated git worktree
#   and Kbuild output directory under `--work-dir`.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMPDIR=${TMPDIR:-$HOME/tmp}
DEFAULT_WS="$HOME/x6871-6.18/ws"

WS="$DEFAULT_WS"
BAZEL_OUT_ROOT=""
WORK_DIR="$TMPDIR/single-boot-work"
OUT=""
DEFAULT_SUFFIX="-rama982"
SUFFIX="${LOCALVERSION_SUFFIX:-$DEFAULT_SUFFIX}"
CLEAN=0
VERIFY=0
ABI_ARGS=()
KEEP_UNUSED=0
REPACK_ONLY=0
KERNELSU_RAMDISK_PATH=""
KERNELSU_OUT=""
DEFAULT_KERNELSU_RAMDISK="${KERNELSU_RAMDISK:-${KSU_RAMDISK:-$HOME/x6871-ref/kernelsu-ramdisk-6.18.lz4}}"

# Hardware limits verified for X6871 (MT6895):
#   - boot_a partition size: 64 MiB (67,108,864 bytes)
#   - DRAM gap from kernelLoadAddr (0x40000000) to dtb (0x47C80000): 124.5 MiB
MAX_BOOT_BYTES=$((64 * 1024 * 1024))
MAX_IMAGE_BYTES=$((115 * 1024 * 1024))

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "[single-boot] $*"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --ws|--out-dir|--work-dir|--out|--suffix|--kernelsu-ramdisk|--kernelsu-out|--ksu-ramdisk|--ksu-out)
            [[ -n ${2:-} && $2 != --* ]] || die "$1 requires a path/value" ;;
    esac
    case "$1" in
        --ws) WS="$2"; shift 2 ;;
        --out-dir) BAZEL_OUT_ROOT="$2"; shift 2 ;;
        --work-dir) WORK_DIR="$2"; shift 2 ;;
        --out) OUT="$2"; shift 2 ;;
        --suffix) SUFFIX="$2"; shift 2 ;;
        --clean) CLEAN=1; shift ;;
        --verify) VERIFY=1; shift ;;
        --use-built-abi) ABI_ARGS+=(--use-built-abi); shift ;;
        --keep-unused) KEEP_UNUSED=1; shift ;;
        --repack-only) REPACK_ONLY=1; shift ;;
        --with-kernelsu|--with-ksu) KERNELSU_RAMDISK_PATH="$DEFAULT_KERNELSU_RAMDISK"; shift ;;
        --kernelsu-ramdisk|--ksu-ramdisk) KERNELSU_RAMDISK_PATH="$2"; shift 2 ;;
        --kernelsu-out|--ksu-out) KERNELSU_OUT="$2"; shift 2 ;;
        -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

if ((${#ABI_ARGS[@]})) && [ "$VERIFY" != "1" ]; then
    die "--use-built-abi requires --verify"
fi

WS=$(realpath "$WS")
[ -n "$BAZEL_OUT_ROOT" ] || BAZEL_OUT_ROOT="$WS/out_bazel_6.18_lts"
BAZEL_OUT_ROOT=$(realpath "$BAZEL_OUT_ROOT")
mkdir -p "$TMPDIR" "$WORK_DIR"
WORK_DIR=$(realpath "$WORK_DIR")
if [ -z "$OUT" ]; then
    OUT="$TMPDIR/x6871/boot-single-6.18-lts${SUFFIX}.img"
fi
mkdir -p "$(dirname "$OUT")"
if [ -n "$KERNELSU_RAMDISK_PATH" ]; then
    [ -f "$KERNELSU_RAMDISK_PATH" ] || die "KernelSU ramdisk not found: $KERNELSU_RAMDISK_PATH"
    KERNELSU_RAMDISK_PATH=$(realpath "$KERNELSU_RAMDISK_PATH")
    if [ -z "$KERNELSU_OUT" ]; then
        if [[ "$OUT" == *.img ]]; then
            KERNELSU_OUT="${OUT%.img}-kernelsu.img"
        else
            KERNELSU_OUT="${OUT}-kernelsu.img"
        fi
    fi
    mkdir -p "$(dirname "$KERNELSU_OUT")"
fi

# Locate Kleaf execroot and artifacts from the completed user + gki build.
EXECROOT=$(ls -dt "$BAZEL_OUT_ROOT"/*/execroot/_main 2>/dev/null | head -1 || true)
[ -d "$EXECROOT" ] || die "Kleaf execroot not found under $BAZEL_OUT_ROOT"
KLEAF_BIN="$EXECROOT/bazel-out/k8-fastbuild/bin"
KLEAF_KDIR="$KLEAF_BIN/common/kernel_aarch64"
KLEAF_CFG_DIR="$KLEAF_BIN/common/kernel_aarch64_config/out_dir"
KLEAF_ENV_SH="$KLEAF_BIN/common/kernel_aarch64_env.sh"

[ -f "$KLEAF_ENV_SH" ] || die "missing $KLEAF_ENV_SH (run build.sh gki first)"
[ -f "$KLEAF_KDIR/vmlinux.symvers" ] || die "missing Kleaf vmlinux.symvers"
[ -f "$KLEAF_KDIR/certs/signing_key.pem" ] || die "missing Kleaf certs/signing_key.pem"
[ -f "$KLEAF_KDIR/certs/signing_key.x509" ] || die "missing Kleaf certs/signing_key.x509"
[ -f "$KLEAF_CFG_DIR/.config" ] || die "missing Kleaf .config"
[ -f "$KLEAF_CFG_DIR/localversion" ] || die "missing Kleaf localversion"

STAGING=$(ls -dt "$KLEAF_BIN"/kernel_device_modules-6.18/mgk_64_k618_customer_modules_install.user/staging/lib/modules/6.18.* 2>/dev/null | head -1 || true)
[ -d "$STAGING" ] || die "OOT module staging dir not found (run build.sh user first)"
KVER_REL=$(basename "$STAGING")

SYS_DLKM_DIR="$KLEAF_BIN/common/kernel_aarch64_modules_install/staging/lib/modules/$KVER_REL"
[ -d "$SYS_DLKM_DIR" ] || die "system_dlkm staging dir not found: $SYS_DLKM_DIR"
SYS_DLKM_LOAD="$KLEAF_BIN/common/kernel_aarch64_system_dlkm_image/system_dlkm.flatten.modules.load"
[ -f "$SYS_DLKM_LOAD" ] || die "system_dlkm.flatten.modules.load not found: $SYS_DLKM_LOAD"

TOOLS_BIN="$WS/prebuilts/kernel-build-tools/linux_musl-x86/bin"
[ -x "$TOOLS_BIN/mkbootimg" ] || die "mkbootimg not found in $TOOLS_BIN"
[ -x "$TOOLS_BIN/avbtool" ] || die "avbtool not found in $TOOLS_BIN"
[ -x "$TOOLS_BIN/unpack_bootimg" ] || die "unpack_bootimg not found in $TOOLS_BIN"

info "workspace     : $WS"
info "Kleaf release : $KVER_REL"
info "staging       : $STAGING"
info "work dir      : $WORK_DIR"

# --- 1. Prepare isolated git worktree of common with opt-in patches --------
COMMON_SRC="$WORK_DIR/common-src"
COMMON_HEAD=$(git -C "$WS/common" rev-parse HEAD)
PATCH1="$ROOT/patches/common-6.18-single-boot-initramfs-last.patch"
PATCH2="$ROOT/patches/common-6.18-single-boot-modload.patch"
[ -f "$PATCH1" ] || die "missing $PATCH1"
[ -f "$PATCH2" ] || die "missing $PATCH2"

NEED_WT_RESET=0
if [ ! -d "$COMMON_SRC/.git" ] && [ ! -f "$COMMON_SRC/.git" ]; then
    NEED_WT_RESET=1
else
    WT_BASE=$(cat "$WORK_DIR/.common-base" 2>/dev/null || true)
    WT_PHASH=$(cat "$WORK_DIR/.patches-sha256" 2>/dev/null || true)
    CUR_PHASH=$(sha256sum "$PATCH1" "$PATCH2" | sha256sum | cut -d' ' -f1)
    if [ "$WT_BASE" != "$COMMON_HEAD" ] || [ "$WT_PHASH" != "$CUR_PHASH" ]; then
        NEED_WT_RESET=1
    fi
fi

if [ "$NEED_WT_RESET" = "1" ]; then
    info "preparing isolated common worktree at $COMMON_SRC (base $COMMON_HEAD)"
    if [ -e "$COMMON_SRC" ]; then
        git -C "$WS/common" worktree remove --force "$COMMON_SRC" 2>/dev/null || rm -rf "$COMMON_SRC"
    fi
    git -C "$WS/common" worktree prune
    git -C "$WS/common" worktree add --detach "$COMMON_SRC" "$COMMON_HEAD"
    git -C "$COMMON_SRC" apply "$PATCH1"
    git -C "$COMMON_SRC" apply "$PATCH2"
    echo "$COMMON_HEAD" > "$WORK_DIR/.common-base"
    sha256sum "$PATCH1" "$PATCH2" | sha256sum | cut -d' ' -f1 > "$WORK_DIR/.patches-sha256"
else
    info "reusing isolated common worktree at $COMMON_SRC (base $COMMON_HEAD)"
fi

# --- 2. Configure Kbuild output directory with Kleaf's exact config & keys -
OUT_SINGLE="$WORK_DIR/out_single"
if [ "$CLEAN" = "1" ]; then
    info "cleaning $OUT_SINGLE"
    rm -rf "$OUT_SINGLE"
fi
mkdir -p "$OUT_SINGLE/certs"

# Compute target kernel release (appending optional LOCALVERSION_SUFFIX before -4k/-16k).
BASE_LOCALVER=$(tr -d '\n' < "$KLEAF_CFG_DIR/localversion")
if [ -n "$SUFFIX" ] && [[ "$BASE_LOCALVER" != *"$SUFFIX" ]]; then
    TARGET_LOCALVER="${BASE_LOCALVER}${SUFFIX}"
else
    TARGET_LOCALVER="$BASE_LOCALVER"
fi
TARGET_REL="${KVER_REL/${BASE_LOCALVER}/${TARGET_LOCALVER}}"

# Always refresh Kleaf's config inputs & ephemeral signing key so signatures
# match system_dlkm from the same Kleaf build.
KLEAF_CFG_SHA=$(sha256sum "$KLEAF_CFG_DIR/.config" | cut -d' ' -f1)
HAVE_WARM_BASE=0
if [ "$NEED_WT_RESET" = "0" ] && \
   [ -f "$OUT_SINGLE/vmlinux.symvers" ] && [ -f "$OUT_SINGLE/System.map" ] && \
   [ -f "$OUT_SINGLE/Module.symvers" ] && \
   [ -f "$OUT_SINGLE/include/config/kernel.release" ] && \
   [ "$(cat "$OUT_SINGLE/include/config/kernel.release" 2>/dev/null || true)" = "$TARGET_REL" ] && \
   [ "$(cat "$OUT_SINGLE/.kleaf-config-sha256" 2>/dev/null || true)" = "$KLEAF_CFG_SHA" ] && \
   cmp -s <(sort "$KLEAF_KDIR/vmlinux.symvers") <(sort "$OUT_SINGLE/vmlinux.symvers") && \
   cmp -s "$KLEAF_KDIR/certs/signing_key.x509" "$OUT_SINGLE/certs/signing_key.x509"; then
    HAVE_WARM_BASE=1
fi

printf '%s\n' "$TARGET_LOCALVER" > "$OUT_SINGLE/localversion"
cp -f "$KLEAF_CFG_DIR/abi_symbollist.raw" "$OUT_SINGLE/abi_symbollist.raw"
cp -f "$KLEAF_CFG_DIR/protected_module_names_list" "$OUT_SINGLE/protected_module_names_list"
cp -f "$KLEAF_KDIR/certs/signing_key.pem" "$OUT_SINGLE/certs/kleaf_signing_key.pem"
cp -f "$KLEAF_KDIR/certs/signing_key.pem" "$OUT_SINGLE/certs/signing_key.pem"
cp -f "$KLEAF_KDIR/certs/signing_key.x509" "$OUT_SINGLE/certs/signing_key.x509"

if [ "$HAVE_WARM_BASE" = "0" ] || [ ! -f "$OUT_SINGLE/.config" ]; then
    cp -f "$KLEAF_CFG_DIR/.config" "$OUT_SINGLE/.config"
    # Enable opt-in single-boot loader; freeze release string via localversion file.
    # Point MODULE_SIG_KEY away from the literal default "certs/signing_key.pem"
    # so certs/Makefile skips its ephemeral keygen rule on cold builds and
    # extracts signing_key.x509 verbatim from Kleaf's key.
    "$COMMON_SRC/scripts/config" --file "$OUT_SINGLE/.config" \
        -e X6871_SINGLE_BOOT_LOADER \
        -d LOCALVERSION_AUTO \
        -d INITRAMFS_FORCE \
        --set-str INITRAMFS_SOURCE "" \
        --set-str MODULE_SIG_KEY "certs/kleaf_signing_key.pem"
    printf '%s\n' "$KLEAF_CFG_SHA" > "$OUT_SINGLE/.kleaf-config-sha256"
fi

info "target release: $TARGET_REL"

# Capture host zstd before Kleaf's hermetic PATH prepends a single-threaded zstd.
HOST_ZSTD=$(command -v zstd || true)

# --- 3. Build base vmlinux + trigger module + relinked Image.lz4 -----------
# Run inside Kleaf's execroot with its exact hermetic toolchain environment.
if [ "$REPACK_ONLY" = "1" ]; then
    info "repack-only mode: reusing existing Image.lz4 and staged /lib/modules"
else
(
    cd "$EXECROOT"
    set +u
    HERMETIC_DIR=$(ls -dt "$EXECROOT"/bazel-out/k8-opt-exec-*/bin/build/kernel/hermetic-tools 2>/dev/null | head -1 || true)
    [ -d "$HERMETIC_DIR" ] || die "Kleaf hermetic-tools not found under $EXECROOT/bazel-out"
    export PATH="$HERMETIC_DIR"
    # shellcheck disable=SC1090
    source "$KLEAF_ENV_SH"
    set -u

    # Override OUT_DIR / KERNEL_DIR for our isolated Kbuild build.
    export OUT_DIR="$OUT_SINGLE"
    export KERNEL_DIR="$COMMON_SRC"
    # Keep system host tools available at end of PATH for python3/cpio/zstd/depmod.
    export PATH="$PATH:/usr/bin:/bin"
    # Re-evaluate Kleaf LDFLAGS/RUSTFLAGS against OUT_SINGLE so rpath stays valid.
    kleaf_internal_eval_ldflags
    kleaf_internal_eval_rust_flags

    # Kleaf's kernel_aarch64_env.sh sets MAKEFLAGS=" -s"; build verbosely enough for errors.
    J=$(nproc)
    KMAKE=(make -C "$COMMON_SRC" O="$OUT_SINGLE" ARCH=arm64 $TOOL_ARGS -j"$J")

    TRIG_DIR="$WORK_DIR/trigger-build"
    TRIG_HASH=""
    if [ "$HAVE_WARM_BASE" = "1" ]; then
        TRIG_HASH=$( { printf '%s\n' "$TARGET_REL"; cat "$ROOT/tools/single-boot/x6871_dlkm_load.c" "$ROOT/tools/single-boot/Makefile" "$OUT_SINGLE/vmlinux.symvers"; } | sha256sum | cut -d' ' -f1 )
    fi
    NEED_TRIG_BUILD=1
    if [ "$HAVE_WARM_BASE" = "1" ] && [ -f "$TRIG_DIR/x6871_dlkm_load.ko" ] && \
       [ "$(cat "$TRIG_DIR/.trigger-sha256" 2>/dev/null || true)" = "$TRIG_HASH" ]; then
        NEED_TRIG_BUILD=0
    fi

    if [ "$HAVE_WARM_BASE" = "0" ]; then
        info "Step 1/4: olddefconfig + build base vmlinux (for trigger module & symvers)"
        "${KMAKE[@]}" olddefconfig >/dev/null
        "${KMAKE[@]}" vmlinux modpost modules_prepare
        awk -F'\t' '$3 == "vmlinux"' "$OUT_SINGLE/Module.symvers" > "$OUT_SINGLE/vmlinux.symvers"
    else
        info "Step 1/4: reusing warm base vmlinux & symvers (skipping double relink)"
        if [ "$NEED_TRIG_BUILD" = "1" ]; then
            "${KMAKE[@]}" modules_prepare
        fi
    fi

    # Verify exact release string & KMI symvers parity BEFORE packing modules.
    SINGLE_REL=$(cat "$OUT_SINGLE/include/config/kernel.release")
    [ "$SINGLE_REL" = "$TARGET_REL" ] || \
        die "kernel.release mismatch: single=$SINGLE_REL expected=$TARGET_REL"
    cmp -s <(sort "$KLEAF_KDIR/vmlinux.symvers") <(sort "$OUT_SINGLE/vmlinux.symvers") || {
        diff -u <(sort "$KLEAF_KDIR/vmlinux.symvers") <(sort "$OUT_SINGLE/vmlinux.symvers") | head -n 40 >&2 || true
        die "vmlinux.symvers differs from Kleaf build!"
    }
    cmp -s "$KLEAF_KDIR/certs/signing_key.x509" "$OUT_SINGLE/certs/signing_key.x509" || \
        die "certs/signing_key.x509 changed during base build!"
    info "base vmlinux PASS: release=$SINGLE_REL, vmlinux.symvers ($(wc -l < "$OUT_SINGLE/vmlinux.symvers") syms) & X.509 100% identical to Kleaf"

    if [ "$NEED_TRIG_BUILD" = "1" ]; then
        info "Step 2/4: build x6871_dlkm_load.ko trigger module"
        rm -rf "$TRIG_DIR"
        mkdir -p "$TRIG_DIR"
        cp "$ROOT/tools/single-boot/x6871_dlkm_load.c" "$ROOT/tools/single-boot/Makefile" "$TRIG_DIR/"
        "${KMAKE[@]}" M="$TRIG_DIR" modules
        [ -f "$TRIG_DIR/x6871_dlkm_load.ko" ] || die "x6871_dlkm_load.ko not built"
        TRIG_HASH=$( { printf '%s\n' "$TARGET_REL"; cat "$ROOT/tools/single-boot/x6871_dlkm_load.c" "$ROOT/tools/single-boot/Makefile" "$OUT_SINGLE/vmlinux.symvers"; } | sha256sum | cut -d' ' -f1 )
        printf '%s\n' "$TRIG_HASH" > "$TRIG_DIR/.trigger-sha256"
    else
        info "Step 2/4: reusing cached x6871_dlkm_load.ko trigger module"
    fi

    info "Step 3/4: stage combined /lib/modules & compress initramfs.cpio.zst (multi-threaded)"
    CPIO="$WORK_DIR/initramfs.cpio"
    CPIO_ZST="$WORK_DIR/initramfs.cpio.zst"
    STAGE_EXTRA=()
    if [ "$KEEP_UNUSED" = "1" ]; then
        STAGE_EXTRA+=(--keep-unused)
    fi
    python3 "$ROOT/tools/single-boot/stage-single-boot.py" \
        --staging "$STAGING" \
        --system-dlkm-dir "$SYS_DLKM_DIR" \
        --system-dlkm-load "$SYS_DLKM_LOAD" \
        --trigger-ko "$TRIG_DIR/x6871_dlkm_load.ko" \
        --system-map "$OUT_SINGLE/System.map" \
        --vmlinux-symvers "$OUT_SINGLE/vmlinux.symvers" \
        --common-dir "$WS/common" \
        --manifest-root "$ROOT" \
        --kbuild-dir "$OUT_SINGLE" \
        --work-dir "$WORK_DIR/stage" \
        --out-cpio "$CPIO" \
        --strip llvm-strip \
        --depmod depmod \
        "${STAGE_EXTRA[@]}"
    # Pre-compress with host multi-threaded zstd (Kleaf's hermetic zstd is built
    # single-threaded and ignores -T0/-B4M). -B4M splits ~89 MiB across many
    # workers instead of 3x32 MiB chunks while keeping a single standard
    # 8 MiB-window zstd frame compatible with lib/decompress_unzstd.c.
    ZSTD_BIN="${HOST_ZSTD:-zstd}"
    "$ZSTD_BIN" -19 -T0 -B4M -f --quiet "$CPIO" -o "$CPIO_ZST"
    info "initramfs.cpio.zst   : $(stat -c%s "$CPIO_ZST") bytes ($(( $(stat -c%s "$CPIO_ZST") / 1048576 )) MiB)"

    info "Step 4/4: relink Image + Image.lz4 with pre-compressed initramfs.cpio.zst"
    if ! grep -Fqx "CONFIG_INITRAMFS_SOURCE=\"$CPIO_ZST\"" "$OUT_SINGLE/.config" || \
       grep -Fqx "CONFIG_INITRAMFS_FORCE=y" "$OUT_SINGLE/.config"; then
        "$COMMON_SRC/scripts/config" --file "$OUT_SINGLE/.config" \
            --set-str INITRAMFS_SOURCE "$CPIO_ZST" \
            -d INITRAMFS_FORCE
        "${KMAKE[@]}" olddefconfig >/dev/null
    fi
    "${KMAKE[@]}" Image Image.lz4 modpost
    awk -F'\t' '$3 == "vmlinux"' "$OUT_SINGLE/Module.symvers" > "$OUT_SINGLE/vmlinux.symvers"

    # Re-assert KMI symvers and X.509 cert parity AFTER relink!
    cmp -s <(sort "$KLEAF_KDIR/vmlinux.symvers") <(sort "$OUT_SINGLE/vmlinux.symvers") || \
        die "vmlinux.symvers changed after initramfs relink!"
    cmp -s "$KLEAF_KDIR/certs/signing_key.x509" "$OUT_SINGLE/certs/signing_key.x509" || \
        die "certs/signing_key.x509 changed after initramfs relink!"
)
fi

# --- 4. Verify Image size & pack boot-single-6.18-lts.img ------------------
IMG_RAW="$OUT_SINGLE/arch/arm64/boot/Image"
IMG_LZ4="$OUT_SINGLE/arch/arm64/boot/Image.lz4"
[ -f "$IMG_RAW" ] || die "missing $IMG_RAW"
[ -f "$IMG_LZ4" ] || die "missing $IMG_LZ4"

RAW_SIZE=$(stat -c%s "$IMG_RAW")
LZ4_SIZE=$(stat -c%s "$IMG_LZ4")
info "Image (uncompressed) : $RAW_SIZE bytes ($((RAW_SIZE / 1048576)) MiB)"
info "Image.lz4            : $LZ4_SIZE bytes ($((LZ4_SIZE / 1048576)) MiB)"
[ "$RAW_SIZE" -le "$MAX_IMAGE_BYTES" ] || \
    die "uncompressed Image ($RAW_SIZE B) exceeds safe limit ($MAX_IMAGE_BYTES B below DTB)"

DM_COMMIT=$(git -C "$WS/kernel_device_modules-6.18" rev-parse --short HEAD 2>/dev/null || echo unknown)
DM_DIRTY=$(git -C "$WS/kernel_device_modules-6.18" status --porcelain 2>/dev/null | wc -l)
VM_COMMIT=$(git -C "$WS/vendor/mediatek/kernel_modules" rev-parse --short HEAD 2>/dev/null || echo unknown)
VM_DIRTY=$(git -C "$WS/vendor/mediatek/kernel_modules" status --porcelain 2>/dev/null | wc -l)
if [ "$DM_DIRTY" -gt 0 ] || [ "$VM_DIRTY" -gt 0 ]; then
    info "WARNING: uncommitted changes in module repos (kernel_dirty=$DM_DIRTY, vendor_dirty=$VM_DIRTY); commit before final repack"
fi
STAGED_COUNT=$(ls "$WORK_DIR/stage/rd/lib/modules"/*.ko | wc -l)
S1_COUNT=$(wc -l < "$WORK_DIR/stage/rd/lib/modules/x6871_batch.load")
S2_COUNT=$(wc -l < "$WORK_DIR/stage/rd/lib/modules/x6871_post_vendor.load")

VWORK=$(mktemp -d "$TMPDIR/single-boot-verify.XXXXXX")
trap 'rm -rf "$VWORK"' EXIT

pack_boot_variant() {
    local out_path="$1"
    local rd_path="${2:-}"
    local tmp_boot="$WORK_DIR/boot.img"
    local rd_size=0
    local rd_md5=""
    local mk_args=(--header_version 4 --kernel "$IMG_LZ4" -o "$tmp_boot")

    if [ -n "$rd_path" ]; then
        rd_size=$(stat -c%s "$rd_path")
        rd_md5=$(md5sum "$rd_path" | cut -d' ' -f1)
        mk_args+=(--ramdisk "$rd_path")
    fi

    rm -f "$tmp_boot"
    "$TOOLS_BIN/mkbootimg" "${mk_args[@]}"

    # Pad to exact boot_a partition size (64 MiB) so boot patchers (e.g. KernelSU)
    # have full headroom inside the image while keeping the AVB hash footer valid.
    "$TOOLS_BIN/avbtool" add_hash_footer \
        --image "$tmp_boot" \
        --partition_size "$MAX_BOOT_BYTES" \
        --partition_name boot \
        --hash_algorithm sha256 \
        --prop "com.android.build.boot.security_patch:2027-03-05"

    "$TOOLS_BIN/avbtool" verify_image --image "$tmp_boot"

    local final_size
    final_size=$(stat -c%s "$tmp_boot")
    [ "$final_size" -le "$MAX_BOOT_BYTES" ] || \
        die "boot image ($final_size B) exceeds boot_a partition size ($MAX_BOOT_BYTES B)"

    rm -rf "$VWORK/unpack"
    mkdir -p "$VWORK/unpack"
    "$TOOLS_BIN/unpack_bootimg" --boot_img "$tmp_boot" --out "$VWORK/unpack" > "$VWORK/hdr.txt"
    grep -q "boot image header version: 4" "$VWORK/hdr.txt" || die "unexpected boot header version"
    grep -q "ramdisk size: $rd_size" "$VWORK/hdr.txt" || \
        die "expected ramdisk size $rd_size in boot v4"

    cp -fT "$tmp_boot" "$out_path"
    local md5
    md5=$(md5sum "$out_path" | cut -d' ' -f1)

    cat > "$out_path.buildinfo" <<EOF
utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)
kernel_release=$TARGET_REL
common_commit=$COMMON_HEAD
kernel_commit=$DM_COMMIT
kernel_dirty_files=$DM_DIRTY
vendor_modules_commit=$VM_COMMIT
vendor_modules_dirty_files=$VM_DIRTY
staged_modules=$STAGED_COUNT
stage1_batch_modules=$S1_COUNT
stage2_post_vendor_modules=$S2_COUNT
image_raw_size=$RAW_SIZE
image_lz4_size=$LZ4_SIZE
boot_ramdisk_size=$rd_size
${rd_md5:+boot_ramdisk_md5=$rd_md5
}boot_image_size=$final_size
boot_image_md5=$md5
EOF

    info "SUCCESS: $out_path"
    info "size   : $final_size bytes ($((final_size / 1048576)) MiB / 64 MiB max, ramdisk=$rd_size B)"
    info "md5    : $md5"
    info "modules: $STAGED_COUNT total (stage1=$S1_COUNT, stage2=$S2_COUNT)"
}

pack_boot_variant "$OUT" ""
if [ -n "$KERNELSU_RAMDISK_PATH" ]; then
    info "packing KernelSU variant with ramdisk: $KERNELSU_RAMDISK_PATH"
    pack_boot_variant "$KERNELSU_OUT" "$KERNELSU_RAMDISK_PATH"
fi

if [ "$VERIFY" = "1" ]; then
    info "running verify-kmi-abi.py --strict-vermagic --single-boot-dir"
    python3 "$ROOT/tools/verify-kmi-abi.py" \
        --kver 6.18 \
        --strict-vermagic \
        --ws "$WS" \
        --out-dir "$BAZEL_OUT_ROOT" \
        "${ABI_ARGS[@]}" \
        --single-boot-dir "$WORK_DIR/stage/rd/lib/modules"
fi
