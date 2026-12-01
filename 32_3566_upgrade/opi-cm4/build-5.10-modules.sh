#!/bin/bash
set -euo pipefail
K=$HOME/opi-kernel-full
CROSS=$HOME/k11c-build/tree/prebuilts/gcc/linux-x86/aarch64/gcc-arm-10.3-2021.07-x86_64-aarch64-none-linux-gnu/bin/aarch64-none-linux-gnu-
cd "$K"
export ARCH=arm64
export CROSS_COMPILE=$CROSS
export LOCALVERSION=-rockchip-rk356x
make -j"$(nproc)" modules
make -j"$(nproc)" dtbs
echo MODULES_OK
