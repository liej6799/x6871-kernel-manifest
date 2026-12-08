#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

common=$(realpath "${1:?Usage: enable-droidspaces.sh KERNEL_COMMON}")
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
baseline=8822b8a9b90c56af2a57c7e08510a3463c33ac06
patch_commit=0fbda4015a33543162269fd229e08634934d2297
patch_sha=059db74ecf615273785f25c54b0b26f61cee9ea330d3b4787cdfd8172778eaad
patch_path=Documentation/resources/kernel-patches/GKI/kernel-6.12/001.GKI-6.12-or-above-fix_sysvipc_kabi.patch
config=arch/arm64/configs/gki_defconfig
required=(SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE)

if ! git -C "$common" merge-base --is-ancestor "$baseline" HEAD; then
    echo "Expected the X6871 6.18-lts kernel baseline $baseline" >&2
    exit 1
fi
if [[ -n $(git -C "$common" status --porcelain) ]]; then
    echo "The kernel checkout must be clean before applying the Droidspaces patch." >&2
    exit 1
fi

mkdir -p "${TMPDIR:-$HOME/tmp}"
patch_file=$(mktemp "${TMPDIR:-$HOME/tmp}/droidspaces.XXXXXX")
trap 'rm -f "$patch_file"' EXIT
curl --fail --silent --show-error --location --retry 3 \
    "https://raw.githubusercontent.com/ravindu644/Droidspaces-OSS/$patch_commit/$patch_path" \
    --output "$patch_file"
printf '%s  %s\n' "$patch_sha" "$patch_file" | sha256sum --check

if ! git -C "$common" apply --reverse --check "$patch_file" 2>/dev/null; then
    git -C "$common" apply --check "$patch_file"
    git -C "$common" apply "$patch_file"
fi

# The in-tree Rust Binder module calls the IPC namespace functions once enabled.
binder_patch="$root/patches/common-6.18-droidspaces-binder-ipc.patch"
if ! git -C "$common" apply --reverse --check "$binder_patch" 2>/dev/null; then
    git -C "$common" apply "$binder_patch"
fi

for setting in "${required[@]}"; do
    "$common/scripts/config" --file "$common/$config" --enable "$setting"
done

git -C "$common" add include/linux/sched.h "$config" ipc/msgutil.c ipc/namespace.c
if ! git -C "$common" diff --cached --quiet; then
    # The single-boot packer builds from a worktree at HEAD.
    git -C "$common" -c user.name='X6871 Droidspaces build' \
        -c user.email='actions@users.noreply.github.com' -c commit.gpgsign=false \
        commit -m 'Enable Droidspaces namespaces with the upstream SysV IPC kABI patch'
fi
git -C "$common" rev-parse HEAD
