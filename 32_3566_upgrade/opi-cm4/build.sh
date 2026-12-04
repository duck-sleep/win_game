#!/bin/bash
# 从空目录编出香橙派 CM4 的整包 update.img，以及换槽用的 boot.img、system.img。
#   bsp fetch + apply：和 K11C 同一套 SDK 基线（U-Boot、Buildroot、打包工具、工具链）
#   opi-cm4/sdk/ 覆盖进树：板级配置、分区表、U-Boot A/B 片段、Buildroot 配置
#   opi-cm4/fetch.sh：香橙派 5.10.160 内核。不跑 SDK 的 ./build.sh kernel，那条是 6.1
#
# 用法: [WIFI_SSID=... WIFI_PSK=...] [EXTRA_OVERLAY=目录] [REFETCH=1] ./build.sh <工作目录>
#   WIFI_SSID / WIFI_PSK  写进镜像的 WiFi，只落在工作目录里
#   EXTRA_OVERLAY         额外拷进根文件系统的目录，例如 root/.ssh/authorized_keys
#   REFETCH=1             重新 fetch + apply。默认 $W/tree 已经套好就直接复用
#   BR2_DL_DIR            Buildroot 源码包缓存，默认 $W/dl。apply.sh 会清空 tree/，缓存不能放在里面
set -euo pipefail
W=${1:?用法: build.sh <工作目录>}
mkdir -p "$W"
W=$(cd "$W" && pwd)
case "$W" in *[[:space:]]*) echo "工作目录不能有空格: $W"; exit 1;; esac
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
case "$W/" in "$REPO"/*) echo "工作目录不要放在仓库里面: $W"; exit 1;; esac
TREE=$W/tree
K=$W/kernel-5.10
BR=$W/br
IMG=$W/images
KVER=5.10.160-rockchip-rk356x
export BR2_DL_DIR=${BR2_DL_DIR:-$W/dl}
mkdir -p "$BR2_DL_DIR"

# SDK 的 ./build.sh 每次开头都要 sudo（mount / losetup），没有免密 sudo 也没设 SUDO_ASKPASS 时会停下来读密码。
# 这里先输一次，后台续期，免得四次 ./build.sh 各问一遍、或者编到一半凭据过期。
if [ -z "${SUDO_ASKPASS:-}" ] && ! sudo -n true 2>/dev/null; then
  sudo -v
  (while sleep 60; do sudo -n true 2>/dev/null || exit 0; done) &
  trap 'kill $! 2>/dev/null' EXIT
fi

if [ "${REFETCH:-0}" = 1 ] || [ ! -f "$W/.tree-applied" ]; then
  rm -f "$W/.tree-applied"
  bash "$REPO/bsp/scripts/fetch.sh" "$W"
  bash "$REPO/bsp/scripts/apply.sh" "$W"
  touch "$W/.tree-applied"
fi
cp -a "$HERE/sdk/." "$TREE/"
sed -i -e "s|@OPI_OVERLAYS@|$BR/k11c $BR/opi|" -e "s|@OPI_USERS@|$BR/users.txt|" \
  "$TREE/buildroot/configs/rockchip_rk3566_opi_cm4_kvm_defconfig"
bash "$HERE/fetch.sh" "$W"

# 5.10 内核、设备树、模块
CROSS=$TREE/prebuilts/gcc/linux-x86/aarch64/gcc-arm-10.3-2021.07-x86_64-aarch64-none-linux-gnu/bin/aarch64-none-linux-gnu-
export ARCH=arm64 CROSS_COMPILE=$CROSS LOCALVERSION=-rockchip-rk356x
make -C "$K" olddefconfig
make -C "$K" -j"$(nproc)" Image dtbs modules
[ "$(make -s -C "$K" kernelrelease)" = "$KVER" ] || { echo "内核版本不是 $KVER"; exit 1; }

# Buildroot overlay，每次从仓库重新生成：k11c 层是 JetKVM 程序，opi 层是 5.10 模块、WiFi 固件和板子自己的文件
rm -rf "$BR"
mkdir -p "$BR/k11c" "$BR/opi"
cp -a "$REPO/overlay/." "$BR/k11c/"
# 走 recovery 的整包升级，A/B 表没有 recovery
rm -f "$BR/k11c/usr/local/sbin/k11c-upgrade.sh"
rm -f "$BR/k11c/etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf.example"
chmod 755 "$BR"/k11c/usr/local/sbin/* "$BR/k11c/opt/k11c-kvm/k11c-cloud" \
  "$BR/k11c/opt/k11c-kvm/k11c-gw" "$BR/k11c/opt/k11c-kvm/vo/fakevo"
while read -r link target; do
  case "$link" in \#*|"") continue;; esac
  mkdir -p "$(dirname "$BR/k11c/$link")"
  ln -sfn "$target" "$BR/k11c/$link"
done < "$REPO/links.txt"
cp "$REPO/users.txt" "$BR/users.txt"

# 这份 Buildroot 是 merged /usr，/lib 是指向 usr/lib 的链接，overlay 里只能写 usr/lib
make -C "$K" modules_install INSTALL_MOD_PATH="$BR/opi/usr" INSTALL_MOD_STRIP=1
rm -f "$BR/opi/usr/lib/modules/$KVER/build" "$BR/opi/usr/lib/modules/$KVER/source"

# 内置的 bcmdhd 启用了 DHD_REQUEST_FW_PATH 且未设 FW_AMPAK_PATH/MODULE_PATH，
# dhd_conf_set_path_params 会把 .config 里的路径剥掉目录并按芯片改名成
# /fw_bcm43456c5_ag.bin 和 /nvram_ap6256.txt，再交由内核 request_firmware 从 /lib/firmware/ 读取。
FW=$TREE/external/rkwifibt/firmware/broadcom/AP6256/wifi
install -D -m 644 "$FW/fw_bcm43456c5_ag.bin" "$BR/opi/usr/lib/firmware/fw_bcm43456c5_ag.bin"
install -D -m 644 "$FW/nvram_ap6256.txt" "$BR/opi/usr/lib/firmware/nvram_ap6256.txt"

WPA=$BR/opi/etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf
if [ -n "${WIFI_SSID:-}" ]; then
  case "$WIFI_SSID${WIFI_PSK:-}" in *\"*|*$'\n'*) echo "WIFI_SSID / WIFI_PSK 不能含双引号或换行"; exit 1;; esac
  [ ${#WIFI_PSK} -ge 8 ] || { echo "WIFI_PSK 至少 8 位"; exit 1; }
  mkdir -p "$(dirname "$WPA")"
  printf 'ctrl_interface=/var/run/wpa_supplicant\nupdate_config=1\nnetwork={\n    ssid="%s"\n    psk="%s"\n    key_mgmt=WPA-PSK\n}\n' \
    "$WIFI_SSID" "$WIFI_PSK" > "$WPA"
  chmod 600 "$WPA"
elif [ ! -f "$BR/k11c/etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf" ]; then
  # 没有网络条目，板上可以用 wpa_cli 加，update_config=1 会写回这个文件
  mkdir -p "$(dirname "$WPA")"
  printf 'ctrl_interface=/var/run/wpa_supplicant\nupdate_config=1\n' > "$WPA"
  chmod 600 "$WPA"
  echo "没给 WIFI_SSID，镜像里的 WiFi 没有网络条目"
fi

if [ -n "${EXTRA_OVERLAY:-}" ]; then
  cp -a "$EXTRA_OVERLAY/." "$BR/opi/"
fi

rev=$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo nogit)
if [ -n "$(git -C "$REPO" status --porcelain -- . 2>/dev/null)" ]; then rev=$rev-dirty; fi
release="opi-cm4-br $(date +%F) $rev 5.10"
mkdir -p "$BR/opi/etc"
echo "$release" > "$BR/opi/etc/k11c-release"

cd "$TREE"

# SDK 的 20-info.sh（RK_ROOTFS_DEBUG_INFO 默认 y）在 target-finalize 时拷
# $TREE/kernel/.config 和 System.map 进目标 /info。香橙派不编 SDK 的 6.1 内核，
# 干净树里没有这俩文件（12-02 的构建能过是因为当时 RK_WIFIBT=y 顺带编过一次
# 6.1 留下了它们）。$TREE/kernel 软链到 kernel-6.1，把 5.10 的真件放过去。
install -D -m 644 "$K/.config" "$TREE/kernel/.config"
install -m 644 "$K/System.map" "$TREE/kernel/System.map"

./build.sh rk3566_rk3568:rockchip_rk3566_orangepi_cm4_buildroot_ab_defconfig
./build.sh uboot
./build.sh rootfs
./build.sh extra-parts

# boot.img：5.10 Image + 设备树 + 资源分区（logo 和 rk-kernel.dtb）
BOOT=$W/boot
rm -rf "$BOOT"
mkdir -p "$BOOT/res" "$IMG"
cp "$K/arch/arm64/boot/Image" "$BOOT/kernel"
cp "$K/arch/arm64/boot/dts/rockchip/rk3566-orangepi-cm4.dtb" "$BOOT/fdt"
cp "$HERE/boot.its" "$BOOT/boot.its"
cp "$TREE/kernel-6.1/logo.bmp" "$TREE/kernel-6.1/logo_kernel.bmp" "$BOOT/res/"
cp "$BOOT/fdt" "$BOOT/res/rk-kernel.dtb"
RT=$W/resource_tool
[ -x "$RT" ] || gcc -O2 -o "$RT" "$TREE/kernel-6.1/scripts/resource_tool.c"
(cd "$BOOT/res" && "$RT" --pack --root=. --image="$BOOT/resource" rk-kernel.dtb logo.bmp logo_kernel.bmp)
(cd "$BOOT" && "$TREE/rkbin/tools/mkimage" -f boot.its -E -p 0x800 boot.img)
cp "$BOOT/boot.img" "$IMG/boot.img"
cp -L "$TREE/output/firmware/rootfs.img" "$IMG/system.img"

bash "$HERE/check-image.sh" "$IMG/boot.img" "$IMG/system.img" "$release"
bash "$HERE/pack-updateimg.sh" "$TREE" "$IMG/boot.img" "$IMG/system.img" "$IMG/update.img"
(cd "$IMG" && sha256sum boot.img system.img update.img > SHA256SUMS)
echo "BUILD_OK $IMG/update.img ($release)"
