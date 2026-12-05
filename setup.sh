#!/bin/bash
# Siapkan workspace kernel X6871 (MT6895 / 6.12 atau 6.18) setelah `repo sync`.
# Jalankan dari root workspace.
#
#   ./setup.sh                 # KVER=6.12 (default, produksi)
#   KVER=6.18 ./setup.sh       # profil 6.18, GKI di path bawaan `common`
#
# Melakukan (idempotent, aman dijalankan berulang):
#   1. MODULE.bazel  <- mgk.MODULE.bazel (root AOSP tidak memuat MGK)
#   2. symlink common-<KVER> -> GKI (kernel-6.12 atau common)
#   3. symlink ../vendor/mediatek (mgk_repo pakai path="../vendor/mediatek")
#   4. patch Kleaf/MGK sesuai profil (6.18)
set -e

die() { echo "ERROR: $*" >&2; exit 1; }

KVER=${KVER:-6.12}
TREE=kernel_device_modules-$KVER
if [ "$KVER" = "6.12" ]; then
  GKI_DIR=kernel-6.12
else
  GKI_DIR=common
fi

MGK_MODULE=build/bazel_mgk_rules/bzlmod/mgk.MODULE.bazel
VM=vendor/mediatek/kernel_modules
HERE=$(cd -- "$(dirname -- "$0")" && pwd)
[ -f "$MGK_MODULE" ] || die "$MGK_MODULE tidak ada; jalankan dari root workspace setelah repo sync"
[ -d "$GKI_DIR" ] || die "$GKI_DIR tidak ada (KVER=$KVER)"
[ -d "$TREE" ] || die "$TREE tidak ada"
[ -d "$VM" ] || die "$VM tidak ada"

# MGK resolves these from the workspace. Never silently use another checkout.
if [ -e ../vendor/mediatek ] || [ -L ../vendor/mediatek ]; then
  [ ../vendor/mediatek -ef vendor/mediatek ] || \
    die "../vendor/mediatek bukan milik workspace ini; gunakan workspace di bawah direktori induk terpisah"
fi
if [ -e common-$KVER ]; then
  [ common-$KVER -ef "$GKI_DIR" ] || die "common-$KVER tidak menunjuk ke $GKI_DIR workspace ini"
fi

# --- 1. MODULE.bazel -------------------------------------------------------
# Root MODULE.bazel harus versi MGK, bukan bazel.MODULE.bazel AOSP:
# mgk.MODULE.bazel sudah include mgk_repo + mgk_kernel_toolchain_ext,
# jadi tidak bentrok dengan use_repo("kernel_toolchain_info") milik Kleaf.
if [ -L MODULE.bazel ] || ! cmp -s MODULE.bazel "$MGK_MODULE"; then
  rm -f MODULE.bazel
  cp "$MGK_MODULE" MODULE.bazel
  echo "MODULE.bazel <- $MGK_MODULE"
fi

# --- 2. common-<KVER> ------------------------------------------------------
[ -e common-$KVER ] || { ln -sfn "$GKI_DIR" common-$KVER; echo "symlink common-$KVER -> $GKI_DIR"; }

# --- 2b. Bazel 8: banyak glob lama memang kosong ---------------------------
if [ "$KVER" = "6.18" ]; then
  touch device.bazelrc
  if ! grep -q 'incompatible_disallow_empty_glob=false' device.bazelrc; then
    printf 'common --incompatible_disallow_empty_glob=false\n' >> device.bazelrc
    echo 'device.bazelrc: allow empty glob (Bazel 8)'
  fi
fi

# --- 3. parent vendor/mediatek --------------------------------------------
if [ ! -e ../vendor/mediatek ]; then
  mkdir -p ../vendor
  ln -sfn "$PWD/vendor/mediatek" ../vendor/mediatek
  echo "symlink ../vendor/mediatek -> $PWD/vendor/mediatek"
fi

# --- 4. patch profil -------------------------------------------------------
if [ "$KVER" = "6.18" ]; then
  MGK_PATCH=$HERE/patches/bazel_mgk_rules-6.18.patch
  [ -f "$MGK_PATCH" ] || die "$MGK_PATCH tidak ada"
  if git -C build/bazel_mgk_rules apply --reverse --check "$MGK_PATCH" 2>/dev/null; then
    echo 'bazel_mgk_rules: patch 6.18 sudah terpasang'
  elif git -C build/bazel_mgk_rules apply --check "$MGK_PATCH"; then
    git -C build/bazel_mgk_rules apply "$MGK_PATCH"
    echo 'bazel_mgk_rules: patch 6.18 terpasang'
  else
    die 'patch bazel_mgk_rules-6.18 tidak dapat diterapkan; cek revisi dan perubahan lokal'
  fi
  # Root MODULE.bazel harus memakai versi yang sudah dipatch (deps main-kernel-2026).
  cp "$MGK_MODULE" MODULE.bazel

  COMMON_RULES_PATCH=$HERE/patches/bazel_common_rules-6.18.patch
  [ -f "$COMMON_RULES_PATCH" ] || die "$COMMON_RULES_PATCH tidak ada"
  if git -C build/bazel_common_rules apply --reverse --check "$COMMON_RULES_PATCH" 2>/dev/null; then
    echo 'bazel_common_rules: patch 6.18 sudah terpasang'
  elif git -C build/bazel_common_rules apply --check "$COMMON_RULES_PATCH"; then
    git -C build/bazel_common_rules apply "$COMMON_RULES_PATCH"
    echo 'bazel_common_rules: patch 6.18 terpasang'
  else
    die 'patch bazel_common_rules-6.18 tidak dapat diterapkan; cek revisi dan perubahan lokal'
  fi

  SUFFIX_PATCH=$HERE/patches/kleaf-localversion-suffix.patch
  [ -f "$SUFFIX_PATCH" ] || die "$SUFFIX_PATCH tidak ada"
  if git -C build/kernel apply --reverse --check "$SUFFIX_PATCH" 2>/dev/null; then
    echo 'Kleaf: patch LOCALVERSION_SUFFIX sudah terpasang'
  elif git -C build/kernel apply --check "$SUFFIX_PATCH"; then
    git -C build/kernel apply "$SUFFIX_PATCH"
    echo 'Kleaf: patch LOCALVERSION_SUFFIX terpasang'
  else
    die 'patch kleaf-localversion-suffix tidak dapat diterapkan; cek perubahan lokal build/kernel'
  fi

  # Profil uji 6.18-lts: patch SHA-gated via git am agar common tetap bersih
  # (tanpa -dirty). Patch hanya berlaku pada pin lts; profil 6.18 default
  # memakai HEAD lain dan tidak menerima patch ini.
  apply_common_lts_patch() {
    local patch=$1 label=$2 base=$3 head

    [ -f "$patch" ] || die "$patch tidak ada"
    if git -C common apply --reverse --check "$patch" 2>/dev/null; then
      echo "common: patch $label sudah terpasang"
      return
    fi

    head=$(git -C common rev-parse HEAD 2>/dev/null || true)
    if [ "$head" != "$base" ]; then
      echo "common: patch $label dilewati (HEAD $head bukan pin lts $base)" >&2
      return
    fi

    git -C common -c core.hooksPath=/dev/null -c commit.gpgsign=false \
      -c user.name="Rama Bondan Prakoso" -c user.email="ramanarubp@gmail.com" \
      am --committer-date-is-author-date "$patch"
    echo "common: patch $label terpasang (git am)"
  }

  # Patch ini melewati pemeriksaan SELinux firmware_load pada pembacaan
  # firmware kernel seperti perilaku 6.12. Fix blk_finish_plug() sudah masuk
  # upstream 6.18.66 (b459d8fc7a59e) sehingga patch blok lama tidak diperlukan.
  apply_common_lts_patch \
    "$HERE/patches/common-6.18-selinux-firmware-load-compat.patch" \
    selinux_firmware_load_compat 8822b8a9b90c56af2a57c7e08510a3463c33ac06
fi

echo
if [ "$KVER" = "6.18" ]; then
  echo 'Selesai. Lanjut:  KVER=6.18 ./build.sh user'
else
  echo 'Selesai. Lanjut:  ./build.sh user  (default OVERLAYS="entry_level_legacy.config X6871.config")'
fi
