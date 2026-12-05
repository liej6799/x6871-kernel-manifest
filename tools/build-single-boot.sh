#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Build an opt-in self-contained single boot.img for X6871 (MT6895, 6.18-lts).
#
# Usage:
#   ./tools/build-single-boot.sh
#   ./tools/build-single-boot.sh --out "$HOME/tmp/6.18.66-single/boot-single-6.18-lts-rama982.img"
#   ./tools/build-single-boot.sh --ws "$HOME/6.18/ws" --out-dir "$HOME/6.18/ws/out_bazel_6.18"
#
# Default LOCALVERSION_SUFFIX is -rama982; override with --suffix or the
# LOCALVERSION_SUFFIX environment variable.
#
# Prerequisites:
#   Both `./build.sh user` and `./build.sh gki` must already have succeeded in
#   the target 6.18-lts workspace (`out_bazel_6.18`). This script never modifies
#   `$WS/common` or any Kleaf build outputs; it uses an isolated git worktree
#   and Kbuild output directory under `--work-dir`.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMPDIR=${TMPDIR:-$HOME/tmp}
DEFAULT_WS="$HOME/x6871-6.18/ws"
[ -d "$DEFAULT_WS" ] || [ ! -d "$HOME/6.18/ws" ] || DEFAULT_WS="$HOME/6.18/ws"

WS="$DEFAULT_WS"
BAZEL_OUT_ROOT=""
WORK_DIR="$TMPDIR/single-boot-work"
OUT=""
DEFAULT_SUFFIX="-rama982"
SUFFIX="${LOCALVERSION_SUFFIX:-$DEFAULT_SUFFIX}"
CLEAN=0

# Hardware limits verified for X6871 (MT6895):
#   - boot_a partition size: 64 MiB (67,108,864 bytes)
#   - DRAM gap from kernelLoadAddr (0x40000000) to dtb (0x47C80000): 124.5 MiB
MAX_BOOT_BYTES=$((64 * 1024 * 1024))
MAX_IMAGE_BYTES=$((115 * 1024 * 1024))

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "[single-boot] $*"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --ws|--out-dir|--work-dir|--out|--suffix)
            [[ -n ${2:-} && $2 != --* ]] || die "$1 requires a path/value" ;;
    esac
    case "$1" in
        --ws) WS="$2"; shift 2 ;;
        --out-dir) BAZEL_OUT_ROOT="$2"; shift 2 ;;
        --work-dir) WORK_DIR="$2"; shift 2 ;;
        --out) OUT="$2"; shift 2 ;;
        --suffix) SUFFIX="$2"; shift 2 ;;
        --clean) CLEAN=1; shift ;;
        -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

WS=$(realpath "$WS")
[ -n "$BAZEL_OUT_ROOT" ] || BAZEL_OUT_ROOT="$WS/out_bazel_6.18"
BAZEL_OUT_ROOT=$(realpath "$BAZEL_OUT_ROOT")
mkdir -p "$TMPDIR" "$WORK_DIR"
WORK_DIR=$(realpath "$WORK_DIR")
if [ -z "$OUT" ]; then
    OUT="$TMPDIR/x6871/boot-single-6.18-lts${SUFFIX}.img"
fi
mkdir -p "$(dirname "$OUT")"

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
HAVE_WARM_BASE=0
if [ -f "$OUT_SINGLE/vmlinux.symvers" ] && [ -f "$OUT_SINGLE/System.map" ] && \
   [ -f "$OUT_SINGLE/Module.symvers" ] && \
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
fi

info "target release: $TARGET_REL"

# --- 3. Build base vmlinux + trigger module + relinked Image.lz4 -----------
# Run inside Kleaf's execroot with its exact hermetic toolchain environment.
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

    if [ "$HAVE_WARM_BASE" = "0" ]; then
        info "Step 1/4: olddefconfig + build base vmlinux (for trigger module & symvers)"
        "${KMAKE[@]}" olddefconfig >/dev/null
        "${KMAKE[@]}" vmlinux modpost modules_prepare
        awk -F'\t' '$3 == "vmlinux"' "$OUT_SINGLE/Module.symvers" > "$OUT_SINGLE/vmlinux.symvers"
    else
        info "Step 1/4: reusing warm base vmlinux & symvers (skipping double relink)"
        "${KMAKE[@]}" modules_prepare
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

    info "Step 2/4: build x6871_dlkm_load.ko trigger module"
    TRIG_DIR="$WORK_DIR/trigger-build"
    rm -rf "$TRIG_DIR"
    mkdir -p "$TRIG_DIR"
    cp "$ROOT/tools/single-boot/x6871_dlkm_load.c" "$ROOT/tools/single-boot/Makefile" "$TRIG_DIR/"
    "${KMAKE[@]}" M="$TRIG_DIR" modules
    [ -f "$TRIG_DIR/x6871_dlkm_load.ko" ] || die "x6871_dlkm_load.ko not built"

    info "Step 3/4: stage combined /lib/modules & compress initramfs.cpio.zst (multi-threaded)"
    CPIO="$WORK_DIR/initramfs.cpio"
    CPIO_ZST="$WORK_DIR/initramfs.cpio.zst"
    python3 "$ROOT/tools/single-boot/stage-single-boot.py" \
        --staging "$STAGING" \
        --system-dlkm-dir "$SYS_DLKM_DIR" \
        --system-dlkm-load "$SYS_DLKM_LOAD" \
        --trigger-ko "$TRIG_DIR/x6871_dlkm_load.ko" \
        --system-map "$OUT_SINGLE/System.map" \
        --vmlinux-symvers "$OUT_SINGLE/vmlinux.symvers" \
        --common-dir "$WS/common" \
        --manifest-root "$ROOT" \
        --work-dir "$WORK_DIR/stage" \
        --out-cpio "$CPIO" \
        --strip llvm-strip \
        --depmod depmod
    # Pre-compress with multi-threaded zstd; usr/Makefile passes .cpio.* through
    # verbatim (compress-y := copy) without double compression or 1-thread stall.
    zstd -19 -T0 -f --quiet "$CPIO" -o "$CPIO_ZST"
    info "initramfs.cpio.zst   : $(stat -c%s "$CPIO_ZST") bytes ($(( $(stat -c%s "$CPIO_ZST") / 1048576 )) MiB)"

    info "Step 4/4: relink Image + Image.lz4 with pre-compressed initramfs.cpio.zst"
    "$COMMON_SRC/scripts/config" --file "$OUT_SINGLE/.config" \
        --set-str INITRAMFS_SOURCE "$CPIO_ZST" \
        -d INITRAMFS_FORCE
    "${KMAKE[@]}" olddefconfig >/dev/null
    "${KMAKE[@]}" Image Image.lz4 modpost
    awk -F'\t' '$3 == "vmlinux"' "$OUT_SINGLE/Module.symvers" > "$OUT_SINGLE/vmlinux.symvers"

    # Re-assert KMI symvers and X.509 cert parity AFTER relink!
    cmp -s <(sort "$KLEAF_KDIR/vmlinux.symvers") <(sort "$OUT_SINGLE/vmlinux.symvers") || \
        die "vmlinux.symvers changed after initramfs relink!"
    cmp -s "$KLEAF_KDIR/certs/signing_key.x509" "$OUT_SINGLE/certs/signing_key.x509" || \
        die "certs/signing_key.x509 changed after initramfs relink!"
)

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

TMP_BOOT="$WORK_DIR/boot.img"
rm -f "$TMP_BOOT"
"$TOOLS_BIN/mkbootimg" \
    --header_version 4 \
    --kernel "$IMG_LZ4" \
    -o "$TMP_BOOT"

# Pad to exact boot_a partition size (64 MiB) so boot patchers (e.g. KernelSU)
# have full headroom inside the image while keeping the AVB hash footer valid.
BOOT_PART_SIZE="$MAX_BOOT_BYTES"
"$TOOLS_BIN/avbtool" add_hash_footer \
    --image "$TMP_BOOT" \
    --partition_size "$BOOT_PART_SIZE" \
    --partition_name boot \
    --hash_algorithm sha256 \
    --prop "com.android.build.boot.security_patch:2027-03-05"

"$TOOLS_BIN/avbtool" verify_image --image "$TMP_BOOT"

FINAL_SIZE=$(stat -c%s "$TMP_BOOT")
[ "$FINAL_SIZE" -le "$MAX_BOOT_BYTES" ] || \
    die "boot image ($FINAL_SIZE B) exceeds boot_a partition size ($MAX_BOOT_BYTES B)"

# Verify unpacked boot image header & banner.
VWORK=$(mktemp -d "$TMPDIR/single-boot-verify.XXXXXX")
trap 'rm -rf "$VWORK"' EXIT
"$TOOLS_BIN/unpack_bootimg" --boot_img "$TMP_BOOT" --out "$VWORK" > "$VWORK/hdr.txt"
grep -q "boot image header version: 4" "$VWORK/hdr.txt" || die "unexpected boot header version"
grep -q "ramdisk size: 0" "$VWORK/hdr.txt" || die "expected ramdisk size 0 in boot v4"

cp -fT "$TMP_BOOT" "$OUT"
MD5=$(md5sum "$OUT" | cut -d' ' -f1)
DM_COMMIT=$(git -C "$WS/kernel_device_modules-6.18" rev-parse --short HEAD 2>/dev/null || echo unknown)
DM_DIRTY=$(git -C "$WS/kernel_device_modules-6.18" status --porcelain 2>/dev/null | wc -l)
VM_COMMIT=$(git -C "$WS/vendor/mediatek/kernel_modules" rev-parse --short HEAD 2>/dev/null || echo unknown)
STAGED_COUNT=$(ls "$WORK_DIR/stage/rd/lib/modules"/*.ko | wc -l)
S1_COUNT=$(wc -l < "$WORK_DIR/stage/rd/lib/modules/x6871_batch.load")
S2_COUNT=$(wc -l < "$WORK_DIR/stage/rd/lib/modules/x6871_post_vendor.load")

cat > "$OUT.buildinfo" <<EOF
utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)
kernel_release=$TARGET_REL
common_commit=$COMMON_HEAD
kernel_commit=$DM_COMMIT
kernel_dirty_files=$DM_DIRTY
vendor_modules_commit=$VM_COMMIT
staged_modules=$STAGED_COUNT
stage1_batch_modules=$S1_COUNT
stage2_post_vendor_modules=$S2_COUNT
image_raw_size=$RAW_SIZE
image_lz4_size=$LZ4_SIZE
boot_image_size=$FINAL_SIZE
boot_image_md5=$MD5
EOF

info "SUCCESS: $OUT"
info "size   : $FINAL_SIZE bytes ($((FINAL_SIZE / 1048576)) MiB / 64 MiB max)"
info "md5    : $MD5"
info "modules: $STAGED_COUNT total (stage1=$S1_COUNT, stage2=$S2_COUNT)"
