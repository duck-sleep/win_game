#!/bin/bash
# Pack the Orange Pi CM4 RKFW from the kernel that is already running on the board.
# That kernel is Orange Pi 5.10.160. The Buildroot rootfs next to it carries
# matching 5.10 modules. Do not pass the SDK's 6.1 Image in here.
set -euo pipefail
TREE=${1:-$HOME/k11c-build/tree}
BOOT=${2:-$HOME/opi-kernel-build/bootpack/boot.img}
ROOT_A=${3:-$HOME/opi-ab-fw/full/system_a.img}
ROOT_B=${4:-$HOME/opi-ab-fw/full/system_b.img}
HERE=$(cd "$(dirname "$0")" && pwd)
FW=$TREE/output/firmware
PACK=$TREE/tools/linux/Linux_Pack_Firmware/rockdev
WORK=$HOME/opi-br-flash

[ -f "$BOOT" ] || { echo "missing 5.10 boot.img: $BOOT"; exit 1; }
[ -f "$ROOT_A" ] || { echo "missing system_a: $ROOT_A"; exit 1; }
[ -f "$ROOT_B" ] || { echo "missing system_b: $ROOT_B"; exit 1; }
ver=$(strings "$BOOT" | grep -m1 'Linux version' || true)
echo "$ver"
case "$ver" in
  *'Linux version 5.10.160-rockchip-rk356x'*) ;;
  *) echo "boot.img is not the debugged 5.10.160 kernel"; exit 1 ;;
esac
mod=$(debugfs -R 'ls lib/modules' "$ROOT_A" 2>/dev/null | grep -m1 '5.10.160-rockchip-rk356x' || true)
[ -n "$mod" ] || { echo "system_a has no 5.10.160 modules"; exit 1; }

rm -rf "$WORK"
mkdir -p "$WORK/Image"
cp "$BOOT" "$WORK/Image/boot.img"
cp "$ROOT_A" "$WORK/Image/system_a.img"
cp "$ROOT_B" "$WORK/Image/system_b.img"
cp "$HERE/../sdk/device/rockchip/.chips/rk3566_rk3568/parameter-opi-cm4-ab.txt" "$WORK/Image/parameter.txt"

python3 - << PY
import zlib, pathlib
data = bytearray(32)
data[0:4] = b"\x00AB0"
data[4] = 1
data[8] = 15
data[9] = 7
data[12] = 14
data[13] = 7
crc = zlib.crc32(bytes(data[:28])) & 0xFFFFFFFF
data[28:32] = crc.to_bytes(4, "big")
img = bytearray(4 * 1024 * 1024)
img[2048:2048 + 32] = data
pathlib.Path("$WORK/Image/misc.img").write_bytes(img)
print("misc crc", hex(crc))
PY

cd "$WORK/Image"
ln -s "$FW/MiniLoaderAll.bin" MiniLoaderAll.bin
ln -s "$FW/uboot.img" uboot.img
ln -s "$FW/oem.img" oem.img
ln -s "$FW/userdata.img" userdata.img
cat > package-file << 'EOF'
# NAME	PATH
package-file	package-file
parameter	parameter.txt
bootloader	MiniLoaderAll.bin
uboot	uboot.img
misc	misc.img
boot_a	boot.img
boot_b	boot.img
oem	oem.img
system_a	system_a.img
system_b	system_b.img
userdata	userdata.img
EOF
TAG=RK$(dd if=MiniLoaderAll.bin bs=1 count=4 skip=21 status=none | rev)
echo "TAG=$TAG"
"$PACK/afptool" -pack ./ update.raw.img
"$PACK/rkImageMaker" -"$TAG" MiniLoaderAll.bin update.raw.img update.img -os_type:androidos
cp -a update.img "$WORK/OPiCM4_ab-buildroot-5.10.img"
md5sum "$WORK/OPiCM4_ab-buildroot-5.10.img" | tee "$WORK/OPiCM4_ab-buildroot-5.10.img.md5"
ls -lh "$WORK/OPiCM4_ab-buildroot-5.10.img"
echo PACK_OK
