#!/bin/bash
# 打包前离线检查 boot.img / system.img 里有没有该有的东西，不用上板。
# 用法: check-image.sh <boot.img> <system.img> [期望的 /etc/k11c-release]
# 不开 pipefail：grep -q 匹配到就退出，前面的 strings / debugfs 收到 SIGPIPE 会被当成失败
set -u
BOOT=${1:?boot.img}
SYS=${2:?system.img}
WANT_RELEASE=${3:-}
REPO=$(cd "$(dirname "$0")/.." && pwd)
KVER=5.10.160-rockchip-rk356x
fail=0
bad() { echo "[check] FAIL $*"; fail=1; }
ok() { echo "[check] ok   $*"; }
dfs() { debugfs -R "$1" "$SYS" 2>/dev/null; }
exists() { dfs "stat $1" | grep -q '^Inode:'; }
mode_of() { dfs "stat $1" | sed -n 's/.*Mode: *\([0-7]*\).*/\1/p' | head -1; }
uid_of() { dfs "stat $1" | sed -n 's/^User: *\([0-9]*\).*/\1/p' | head -1; }

if strings "$BOOT" | grep -q "Linux version $KVER"; then ok "boot.img 内核 $KVER"; else bad "boot.img 不是 $KVER"; fi

if [ -n "$WANT_RELEASE" ]; then
  got=$(dfs "cat /etc/k11c-release")
  [ "$got" = "$WANT_RELEASE" ] && ok "k11c-release: $got" || bad "k11c-release 是 '$got'，应为 '$WANT_RELEASE'"
fi

exists "/usr/lib/modules/$KVER/modules.dep" && ok "5.10 模块" || bad "缺 /usr/lib/modules/$KVER"
stray=$(dfs "ls -p /usr/lib/modules" | awk -F/ '$6 != "" && $6 != "." && $6 != ".." && $6 != "'"$KVER"'" {print $6}')
[ -z "$stray" ] && ok "/usr/lib/modules 没有别的内核的东西" || bad "/usr/lib/modules 里多了: $(echo $stray)"

for f in /usr/lib/firmware/fw_bcm43456c5_ag.bin /usr/lib/firmware/nvram_ap6256.txt \
         /etc/ssl/certs/ca-certificates.crt /etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf \
         /usr/local/sbin/device_cloud.py /usr/local/sbin/k11c-ab-mark.py /usr/local/sbin/k11c-ab-update.py \
         /opt/k11c-kvm/kvm_server.py; do
  exists "$f" && ok "$f" || bad "缺 $f"
done
exists /usr/local/sbin/k11c-upgrade.sh && bad "k11c-upgrade.sh 不该在 A/B 镜像里" || ok "没有 k11c-upgrade.sh"

for f in /opt/k11c-kvm/k11c-cloud /opt/k11c-kvm/k11c-gw /opt/k11c-kvm/vo/fakevo /usr/local/sbin/k11c-gadget.sh; do
  m=$(mode_of "$f"); u=$(uid_of "$f")
  [ "$m" = 0755 ] && [ "$u" = 0 ] && ok "$f 0755 root" || bad "$f mode=$m uid=$u"
done

ssl=$(dfs "ls -p /usr/lib" | awk -F/ '$6 ~ /^python3\./ {print $6}' | head -1)
if [ -n "$ssl" ] && dfs "ls -p /usr/lib/$ssl/lib-dynload" | grep -q '/_ssl\.'; then ok "Python 有 _ssl"; else bad "Python 没有 _ssl，板上认领换不了令牌"; fi

while read -r link target; do
  case "$link" in \#*|"") continue;; esac
  dfs "stat /$link" | grep -q 'Type: symlink' && ok "开机项 $(basename "$link")" || bad "缺开机项 /$link"
done < "$REPO/links.txt"

[ "$fail" = 0 ] && echo "CHECK_OK" || { echo "CHECK_FAIL"; exit 1; }
