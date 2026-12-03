#!/bin/bash
# 从空目录编出香橙派 CM4 的 RKFW。步骤和 K11C 的 bsp/README.md 对齐：
#   bsp fetch + apply 得到 SDK（U-Boot、Buildroot、打包工具、工具链）
#   本目录 fetch.sh 得到 5.10.160 内核
#   不跑 ./build.sh kernel，那条编的是 6.1
# 用法: ./build.sh <工作目录>
set -euo pipefail
W=${1:?用法: build.sh <工作目录>}
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
TREE=$W/tree
K=$W/kernel-5.10

bash "$REPO/bsp/scripts/fetch.sh" "$W"
bash "$REPO/bsp/scripts/apply.sh" "$W"
bash "$HERE/fetch.sh" "$W"

# 和 K11C 一样，Buildroot 配置里写死了这两个路径。
mkdir -p /home/rk/k11c
cp -a "$REPO/overlay/." /home/rk/k11c/k11c-br-overlay/
cp -a "$HERE/rootfs-overlay/." /home/rk/k11c/opi-cm4-overlay/
cp "$REPO/users.txt" /home/rk/k11c/k11c-br-users.txt
cp "$REPO/links.txt" /home/rk/k11c/links.txt
chmod 755 /home/rk/k11c/k11c-br-overlay/usr/local/sbin/* \
  /home/rk/k11c/k11c-br-overlay/opt/k11c-kvm/k11c-cloud \
  /home/rk/k11c/k11c-br-overlay/opt/k11c-kvm/k11c-gw \
  /home/rk/k11c/k11c-br-overlay/opt/k11c-kvm/vo/fakevo
while read -r link target; do
  [ -n "$link" ] || continue
  case "$link" in \#*) continue;; esac
  mkdir -p "$(dirname "/home/rk/k11c/k11c-br-overlay/$link")"
  ln -sfn "$target" "/home/rk/k11c/k11c-br-overlay/$link"
done < /home/rk/k11c/links.txt
if [ ! -f /home/rk/k11c/k11c-br-overlay/etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf ]; then
  cp /home/rk/k11c/k11c-br-overlay/etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf.example \
    /home/rk/k11c/k11c-br-overlay/etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf
  echo "WiFi 配置是 example 的空壳，要上网请自己填，不要提交"
fi

cd "$TREE"
./build.sh rk3566_rk3568:rockchip_rk3566_orangepi_cm4_buildroot_ab_defconfig
./build.sh uboot
./build.sh rootfs
./build.sh extra-parts

CROSS=$TREE/prebuilts/gcc/linux-x86/aarch64/gcc-arm-10.3-2021.07-x86_64-aarch64-none-linux-gnu/bin/aarch64-none-linux-gnu-
export ARCH=arm64
export CROSS_COMPILE=$CROSS
export LOCALVERSION=-rockchip-rk356x
make -C "$K" olddefconfig
make -C "$K" -j"$(nproc)" Image dtbs modules

BOOT=$W/boot
rm -rf "$BOOT"
mkdir -p "$BOOT/res"
cp "$K/arch/arm64/boot/Image" "$BOOT/kernel"
cp "$K/arch/arm64/boot/dts/rockchip/rk3566-orangepi-cm4.dtb" "$BOOT/fdt"
cp "$HERE/boot.its" "$BOOT/boot.its"
cp "$TREE/kernel-6.1/logo.bmp" "$TREE/kernel-6.1/logo_kernel.bmp" "$BOOT/res/"
cp "$BOOT/fdt" "$BOOT/res/rk-kernel.dtb"
RT=$TREE/kernel-6.1/scripts/resource_tool
if [ ! -x "$RT" ]; then
  gcc -O2 -o "$RT" "$TREE/kernel-6.1/scripts/resource_tool.c"
fi
(
  cd "$BOOT/res"
  "$RT" --pack --root=. --image="$BOOT/resource" \
    rk-kernel.dtb logo.bmp logo_kernel.bmp
)
(
  cd "$BOOT"
  "$TREE/rkbin/tools/mkimage" -f boot.its -E -p 0x800 boot.img
)
strings "$BOOT/boot.img" | grep -m1 'Linux version 5.10.160-rockchip-rk356x'

MOD=$W/modules
rm -rf "$MOD"
make -C "$K" modules_install INSTALL_MOD_PATH="$MOD" INSTALL_MOD_STRIP=1

ROOT=$W/root
rm -rf "$ROOT"
mkdir -p "$ROOT"
debugfs -R "rdump / $ROOT" "$TREE/output/firmware/rootfs.img" || true
rm -rf "$ROOT/lib/modules/6.1"* "$ROOT/lib/modules/5.10.160-rockchip-rk356x"
mkdir -p "$ROOT/lib/modules"
cp -a "$MOD/lib/modules/5.10.160-rockchip-rk356x" "$ROOT/lib/modules/"
printf '%s\n' 'opi-cm4-br 2026-12-01 5.10' > "$ROOT/etc/k11c-release"
mkdir -p "$ROOT/lib/firmware/cyw43455"
if [ -f "$ROOT/lib/firmware/fw_bcm43456c5_ag.bin" ]; then
  ln -sfn ../fw_bcm43456c5_ag.bin "$ROOT/lib/firmware/cyw43455/fw_bcm43455c0_ag.bin"
fi
if [ -f "$ROOT/lib/firmware/nvram_ap6256.txt" ]; then
  ln -sfn ../nvram_ap6256.txt "$ROOT/lib/firmware/cyw43455/nvram_ap6255.txt"
fi
mkdir -p "$W/images"
mke2fs -t ext4 -d "$ROOT" -L opi_root -F "$W/images/system.img" 1G
python3 "$HERE/fix-uids.py" "$ROOT" "$W/images/system.img"
e2fsck -fy "$W/images/system.img"

bash "$HERE/pack-updateimg.sh" "$TREE" "$BOOT/boot.img" \
  "$W/images/system.img" "$W/images/system.img"
cp -a "$HOME/opi-br-flash/OPiCM4_ab-buildroot-5.10.img" "$W/images/update.img"
echo "BUILD_OK $W/images/update.img"
