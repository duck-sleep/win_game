# 香橙派 CM4：和 K11C 一样，拉公开源码编出烧录包

K11C 的做法是 `bsp/versions.lock` 钉住每个公开仓库的提交，`fetch.sh` 拉下来，`apply.sh` 打补丁，再 `./build.sh` 出 `update.img`。香橙派走同一条，只多一个内核：板上跑的是香橙派官方 **5.10.160**，不是 SDK 里的 6.1。6.1 和这份模块对不上，烧进去起不来。

WiFi 密码、公网令牌、`update.img` 不进仓库。新机器编出来的系统要自己填 WiFi，公网要重新认领。

## 和 K11C 差在哪

| | K11C | 香橙派 CM4 |
|---|---|---|
| SDK、U-Boot、Buildroot、打包工具 | `bsp/versions.lock` + `fetch.sh` + `apply.sh` | 同一套 |
| 内核 | SDK 的 6.1.141，`./build.sh kernel` | `opi-cm4/versions.lock` 钉住 `linux-orangepi` 的 `5b622f37c`，再打 `5.10-f_hid.patch` |
| 内核配置 | 补丁改 `rockchip_linux_defconfig` | 仓库里的 `opi-cm4/kernel/rk3566-orangepi-cm4.config`，就是板上这份 |
| 分区 | `parameter-k11c-ab.txt` | `parameter-opi-cm4-ab.txt`，布局相同，eMMC 约 7.3GB |

## 步骤（新 Ubuntu，从空目录到 update.img）

主机依赖和 K11C 相同，见 [bsp/README.md](../bsp/README.md)。不要用 root 账号编译。

```bash
git clone <本仓库URL> && cd 32_3566_upgrade
W=~/opi-rebuild          # 不要放在本仓库里面
bash opi-cm4/build.sh "$W"
```

`build.sh` 里面按顺序做这些事：

1. `bsp/scripts/fetch.sh`、`apply.sh`：公开基线加补丁，得到 `$W/tree`。
2. `opi-cm4/fetch.sh`：把 5.10.160 拉到 `$W/kernel-5.10`，打 HID 补丁，放入 `.config`。
3. 把 `overlay/` 和 `opi-cm4/rootfs-overlay/` 拷到 `/home/rk/k11c/`，并按 `links.txt` 挂上开机服务。`overlay/` 里有认领脚本 `usr/local/sbin/device_cloud.py`、云客户端 `opt/k11c-kvm/k11c-cloud`、局域网页面和 `fakevo`。两层目录写在同一条 `BR2_ROOTFS_OVERLAY` 里，分开写两行 `+=` 时后一行会盖掉前一行，JetKVM 程序就进不了镜像。
4. 在 `$W/tree` 里选 `rockchip_rk3566_orangepi_cm4_buildroot_ab_defconfig`，分开跑 `./build.sh uboot` 和 `./build.sh rootfs`。不要跑 `./build.sh kernel`。
5. 用 SDK 里的工具链编 5.10 的 `Image`、设备树和模块。`LOCALVERSION=-rockchip-rk356x`，编出来的版本串是 `5.10.160-rockchip-rk356x`。
6. 用 `opi-cm4/boot.its` 打 `boot.img`（`arch = "arm64"`）。SDK 自带的 `boot.its` 把架构留空，U-Boot 会报 Unsupported Architecture。
7. 根文件系统里换上刚编的 5.10 模块，版本戳写成 `opi-cm4-br 2026-12-01 5.10`，打成 RKFW。

产物：`$W/images/update.img`。RKDevTool 用 **Upgrade Firmware** 打开。`rootfs` 和 K11C 一样要编很久。

2026-12-01 板上烧过的那包就是这条路径打的：内核 `5.10.160-rockchip-rk356x`，从 A 槽起来后切到 B 槽，`android_slotsufix=_b`，B 槽版本戳 `opi-cm4-br 2026-12-01 5.10 slot-b`。

## 公网认领

镜像里带认领页和云客户端。板子连上局域网后：

1. 浏览器打开 `http://<板子IP>:8010`，用 Google 账号登录。
2. 页面显示「已收到」后，把一次性令牌换成长期令牌，写入 `/etc/k11c/cloud.json`（权限 `0600`，`sku` 必须是 `k11c-rk3566`）。这个文件不进 git。
3. `systemctl enable --now k11c-cloud`。日志出现 `connected` 后，用同一个账号打开 `https://app.jetkvm.com`。

## 烧录

线接底板 **USB3-A Device**（公对公），按住 BOOT 上电，工具认出 MASKROM 后选 `update.img`。

起来后串口上应看到：

- `/etc/k11c-release` 是 `opi-cm4-br 2026-12-01 5.10`
- `uname -r` 是 `5.10.160-rockchip-rk356x`
- `/proc/cmdline` 里有 `android_slotsufix=_a`

换槽和 K11C 相同，见仓库根目录 README 的「换槽升级」。
