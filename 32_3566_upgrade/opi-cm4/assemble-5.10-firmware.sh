#!/bin/bash
# Turn the 5.10.160 modules build into an RKFW image.
# Userspace is the rootfs already running on the board. Modules are the ones
# just built from ~/opi-kernel-full, so they match that kernel.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
K=$HOME/opi-kernel-full
TREE=$HOME/k11c-build/tree
BASE=$HOME/opi-ab-fw/full/system_a.img
BOOT=$HOME/opi-kernel-build/bootpack/boot.img
WORK=$HOME/opi-kernel-build/fw-5.10
CROSS=$TREE/prebuilts/gcc/linux-x86/aarch64/gcc-arm-10.3-2021.07-x86_64-aarch64-none-linux-gnu/bin/aarch64-none-linux-gnu-

grep -q MODULES_OK "$HOME/opi-kernel-build/modules.log"
ver=$(strings "$BOOT" | grep -m1 'Linux version 5.10.160-rockchip-rk356x' || true)
[ -n "$ver" ] || { echo "boot.img is not 5.10.160"; exit 1; }
echo "$ver"

export ARCH=arm64
export CROSS_COMPILE=$CROSS
export LOCALVERSION=-rockchip-rk356x
rm -rf "$WORK"
mkdir -p "$WORK/mod" "$WORK/root"
make -C "$K" modules_install INSTALL_MOD_PATH="$WORK/mod" INSTALL_MOD_STRIP=1
ls -d "$WORK/mod"/lib/modules/5.10.160-rockchip-rk356x

echo 'extracting rootfs'
debugfs -R "rdump / $WORK/root" "$BASE"
rm -rf "$WORK/root/lib/modules/5.10.160-rockchip-rk356x"
mkdir -p "$WORK/root/lib/modules"
cp -a "$WORK/mod/lib/modules/5.10.160-rockchip-rk356x" "$WORK/root/lib/modules/"
printf '%s\n' 'opi-cm4-br 2026-12-01 5.10' > "$WORK/root/etc/k11c-release"

echo 'making ext4'
mke2fs -t ext4 -d "$WORK/root" -L opi_root -F "$WORK/system.img" 1G
python3 "$HERE/fix-uids.py" "$WORK/root" "$WORK/system.img"
e2fsck -fy "$WORK/system.img"
debugfs -R 'cat etc/k11c-release' "$WORK/system.img"
debugfs -R 'ls lib/modules' "$WORK/system.img"

cp -a "$WORK/system.img" "$WORK/system_a.img"
cp -a "$WORK/system.img" "$WORK/system_b.img"
bash "$HERE/pack-updateimg.sh" "$TREE" "$BOOT" "$WORK/system_a.img" "$WORK/system_b.img"
echo ASSEMBLE_OK
