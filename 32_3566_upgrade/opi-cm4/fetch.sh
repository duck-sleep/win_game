#!/bin/bash
# 按 versions.lock 把香橙派 5.10.160 内核拉到 <工作目录>/kernel-5.10，打上 HID 补丁，放入已启动过的 .config。
# 用法: ./fetch.sh <工作目录>
set -euo pipefail
W=${1:?用法: fetch.sh <工作目录>}
HERE=$(cd "$(dirname "$0")" && pwd)
dest=$W/kernel-5.10

while IFS=$'\t' read -r comp method url ref commit sha || [ -n "$comp" ]; do
  case "$comp" in \#*|"") continue;; esac
  [ "$comp" = kernel-5.10 ] || continue
  mkdir -p "$W"
  if [ ! -d "$dest/.git" ]; then
    echo "== fetch $comp ($ref) =="
    ok=0
    for i in 1 2 3; do
      rm -rf "$dest"
      mkdir -p "$dest"
      git -C "$dest" init -q
      git -C "$dest" remote add origin "$url" 2>/dev/null || true
      if git -C "$dest" fetch --depth 1 origin "$commit" 2>/dev/null; then
        ok=1; break
      fi
      echo "fetch 重试 $i $comp"; sleep 5
    done
    if [ "$ok" -eq 0 ]; then
      rm -rf "$dest"
      for i in 1 2 3; do
        git clone --single-branch -b "$ref" "$url" "$dest" && { ok=1; break; }
        echo "clone 重试 $i $comp"; rm -rf "$dest"; sleep 5
      done
      [ "$ok" -eq 1 ] || { echo "FETCH_FAIL $comp"; exit 1; }
    fi
  fi
  git -C "$dest" checkout -q "$commit" 2>/dev/null || git -C "$dest" checkout -q FETCH_HEAD
  if ! grep -q 'Enable IN endpoint FAILED! ret=' "$dest/drivers/usb/gadget/function/f_hid.c"; then
    git -C "$dest" apply "$HERE/5.10-f_hid.patch"
  fi
  cp "$HERE/kernel/rk3566-orangepi-cm4.config" "$dest/.config"
  echo "$comp $(git -C "$dest" rev-parse HEAD)"
done < "$HERE/versions.lock"
echo FETCH_KERNEL_OK
