#!/bin/bash
# 把 SDK 编出的 loader/uboot/oem/userdata 和 5.10 的 boot.img、Buildroot 的 system.img 打成 RKFW。
# 两个槽烧同一份内容，misc 让 A 先起；B 在第一次换槽升级时才会被写成新系统。
# 用法: pack-updateimg.sh <tree> <boot.img> <system.img> <输出 update.img>
set -euo pipefail
TREE=${1:?tree}
BOOT=${2:?boot.img}
SYS=${3:?system.img}
OUT=${4:?update.img}
HERE=$(cd "$(dirname "$0")" && pwd)
FW=$TREE/output/firmware
PACK=$TREE/tools/linux/Linux_Pack_Firmware/rockdev
WORK=$(dirname "$OUT")/pack

for f in "$BOOT" "$SYS" "$FW/MiniLoaderAll.bin" "$FW/uboot.img" "$FW/oem.img" "$FW/userdata.img"; do
  [ -f "$f" ] || { echo "缺 $f"; exit 1; }
done
strings "$BOOT" | grep 'Linux version 5.10.160-rockchip-rk356x' >/dev/null || { echo "$BOOT 不是 5.10.160"; exit 1; }

rm -rf "$WORK"
mkdir -p "$WORK"
cp "$BOOT" "$WORK/boot.img"
cp "$SYS" "$WORK/system.img"
cp -L "$FW/MiniLoaderAll.bin" "$FW/uboot.img" "$FW/oem.img" "$FW/userdata.img" "$WORK/"
cp "$HERE/sdk/device/rockchip/.chips/rk3566_rk3568/parameter-opi-cm4-ab.txt" "$WORK/parameter.txt"

# misc 偏移 2048 是 Android AVB 的 AvbABData：A 优先级 15、B 14，各 7 次，CRC32 大端写在第 28 字节
python3 - "$WORK/misc.img" << 'PY'
import sys, zlib
data = bytearray(32)
data[0:4] = b"\x00AB0"
data[4] = 1
data[8], data[9] = 15, 7
data[12], data[13] = 14, 7
data[28:32] = (zlib.crc32(bytes(data[:28])) & 0xFFFFFFFF).to_bytes(4, "big")
img = bytearray(4 << 20)
img[2048:2080] = data
open(sys.argv[1], "wb").write(img)
PY

cd "$WORK"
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
system_a	system.img
system_b	system.img
userdata	userdata.img
EOF
TAG=RK$(dd if=MiniLoaderAll.bin bs=1 count=4 skip=21 status=none | rev)
"$PACK/afptool" -pack ./ update.raw.img
"$PACK/rkImageMaker" -"$TAG" MiniLoaderAll.bin update.raw.img "$OUT" -os_type:androidos
rm -rf "$WORK"
ls -lh "$OUT"
echo PACK_OK
