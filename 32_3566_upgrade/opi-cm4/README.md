# 香橙派 CM4：从公开源码编出 5.10 Buildroot + A/B + 公网 JetKVM

一条命令从空目录编出 RKDevTool 能烧的 `update.img`。板子起来后是和 K11C 一样的 KVM：Type-C 上的键盘、绝对鼠标、串口，局域网页面 `:8000`，公网 `app.jetkvm.com`，A/B 两套根文件系统。

内核用香橙派官方 **5.10.160**（`linux-orangepi`，`orange-pi-5.10-rk35xx`），不是 SDK 里的 6.1。U-Boot、Buildroot、打包工具、工具链和 K11C 用同一套 bsp 基线；根文件系统里的 KVM 程序和 K11C 共用仓库根目录的 `overlay/`。香橙派自己的东西都在本目录，不往 K11C 的补丁序列里加东西，K11C 的 L1 校验不受影响。

## 目录

| 文件 | 作用 |
|---|---|
| `build.sh` | 入口。fetch、套补丁、编内核、生成 overlay、编 U-Boot 和 Buildroot、打 boot.img、检查、打包 |
| `fetch.sh`、`versions.lock` | 按钉住的提交拉 5.10 内核，打 `5.10-f_hid.patch`，放入 `kernel/rk3566-orangepi-cm4.config` |
| `5.10-f_hid.patch` | f_hid 的 IN 端点 `wMaxPacketSize` 为 0 时补上报告长度，否则 Windows 枚举不到 HID |
| `kernel/rk3566-orangepi-cm4.config` | 板上调好的那份 5.10 `.config`。WiFi 驱动 `bcmdhd` 编进内核 |
| `sdk/` | 按 SDK 相对路径覆盖进树：板级配置、分区表 `parameter-opi-cm4-ab.txt`、U-Boot A/B 片段、Buildroot 配置 |
| `boot.its` | FIT 描述。`arch = "arm64"`；SDK 自带的那份架构留空，U-Boot 会报 Unsupported Architecture |
| `check-image.sh` | 打包前离线检查 boot.img 和 system.img，不用上板 |
| `pack-updateimg.sh` | 打 RKFW，写 misc 初值（A 优先） |
| `history/` | 早期调研（官方 Ubuntu 镜像、路线 B）。只作记录，编译不用 |

## 编译

主机依赖和 K11C 相同，见 [bsp/README.md](../bsp/README.md)。Ubuntu 22.04，普通用户（不要 root），硬盘留 60GB。

```bash
git clone <本仓库URL> && cd <仓库>/32_3566_upgrade
WIFI_SSID='你的WiFi' WIFI_PSK='密码' bash opi-cm4/build.sh ~/opi-build
```

- 工作目录不要放在仓库里。WiFi 只写进工作目录里生成的 overlay，不进仓库。
- SDK 的 `./build.sh` 要 sudo（mount / losetup）。脚本开头会让你输一次密码并在后台续期。挂在后台编时，先设好免密 sudo 或 `SUDO_ASKPASS`。
- 第一次要下载 SDK 基线、内核和 Buildroot 的源码包，编译几个小时。Buildroot 源码包缓存在 `~/opi-build/dl`（可用 `BR2_DL_DIR` 指到别处）。如果代理用的是 fake-ip DNS，部分源码包会 404，可以先把别处的 `dl/` 拷进来。
- 再跑一次会复用已经套好的 `tree/` 和内核；bsp 补丁有变化时加 `REFETCH=1`。改了 Buildroot 配置或删改了 overlay 里的文件路径时，要删掉 `tree/buildroot/output` 再编，Buildroot 增量编译不会删掉已经装进去的旧文件。

可选环境变量：

| 变量 | 作用 |
|---|---|
| `WIFI_SSID`、`WIFI_PSK` | 镜像自带的 WiFi。不给的话 WiFi 配置里没有网络条目，开机后用串口 `wpa_cli` 加 |
| `EXTRA_OVERLAY` | 额外拷进根文件系统的目录。例如放 `root/.ssh/authorized_keys`，SSH 才能用 root 登录 |
| `REFETCH=1` | 重新 fetch + apply |

### build.sh 做了什么

1. `bsp/scripts/fetch.sh`、`apply.sh` 得到 `$W/tree`，再把本目录 `sdk/` 覆盖进去。Buildroot 配置里的 overlay 路径换成 `$W/br/...`。
2. `fetch.sh` 拉 5.10 内核，用 SDK 的 gcc 10.3 编 `Image`、设备树、模块，确认版本是 `5.10.160-rockchip-rk356x`。
3. 重新生成 overlay：
   - `$W/br/k11c`：仓库的 `overlay/`，按 `links.txt` 挂上开机服务。去掉走 recovery 的 `k11c-upgrade.sh`，这张 A/B 表没有 recovery。
   - `$W/br/opi`：5.10 模块（`/usr/lib/modules`）；AP6256 的 WiFi 固件（`fw_bcm43456c5_ag.bin`、`nvram_ap6256.txt`，放到 `/usr/lib/firmware/`，对应内核内置 `bcmdhd` 的 `request_firmware` 路径）；WiFi 配置；版本戳 `/etc/k11c-release`，内容是 `opi-cm4-br <日期> <git 提交> 5.10`。
4. SDK 选 `rockchip_rk3566_orangepi_cm4_buildroot_ab_defconfig`，跑 `uboot`、`rootfs`、`extra-parts`。不跑 `kernel`。板级配置关掉了 SDK 的 wifibt：它会为了一个用不上的 6.1 `bcmdhd.ko` 把整个 6.1 内核编一遍。
5. 用 `boot.its` 打 5.10 的 `boot.img`。根文件系统直接用 Buildroot 的 `rootfs.ext2`，属主和权限由 Buildroot 的 fakeroot 决定。
6. `check-image.sh` 检查内核版本、5.10 模块、`/usr/lib/modules` 里没有别的内核、WiFi 固件、证书、JetKVM 程序和权限、Python 的 `_ssl`、`links.txt` 里每个开机项。有一项不对就停。
7. 打包。

产物在 `$W/images/`：

| 文件 | 用途 |
|---|---|
| `update.img` | 整包，RKDevTool 烧 |
| `boot.img`、`system.img` | 换槽升级用 |
| `SHA256SUMS` | 上面三个的校验和 |

## 烧录

线接底板 **USB3-A Device**（公对公），按住 BOOT 上电，RKDevTool 认出 MASKROM 后在 **Upgrade Firmware** 里选 `update.img`。

串口调试口 1500000 波特率。起来后应看到：

- `cat /etc/k11c-release`：`opi-cm4-br <日期> <提交> 5.10`
- `uname -r`：`5.10.160-rockchip-rk356x`
- `/proc/cmdline` 里有 `android_slotsufix=_a`
- 开机一分钟内 `k11c-ab-mark` 把 A 槽标成 successful

## 第一次开机

**WiFi**：编译时给了 `WIFI_SSID` 就会自己连上。没给的话从串口：

```sh
wpa_cli -i wlan0 add_network            # 返回编号，比如 0
wpa_cli -i wlan0 set_network 0 ssid '"你的WiFi"'
wpa_cli -i wlan0 set_network 0 psk '"密码"'
wpa_cli -i wlan0 enable_network 0
wpa_cli -i wlan0 save_config
```

**局域网 KVM**：`http://<板子IP>:8000`，或者 `http://orangepi-cm4.local:8000`。

**公网认领**：没有 `/etc/k11c/cloud.json` 时板子在 `:8010` 开认领页。

1. 同一 WiFi 的电脑或手机打开 `http://<板子IP>:8010`，点 Google 登录。全程同一个浏览器。
2. 跳回板子后页面写「认领完成」。板子自己用 HTTPS 换长期令牌，写进 `/etc/k11c/cloud.json`（0600），拉起 `k11c-cloud`，认领页随即关闭。
3. 用同一个 Google 账号打开 `https://app.jetkvm.com`。`journalctl -u k11c-cloud` 里有 `connected`；有人连接时出现 `rtp #`。

`cloud.json` 只在板上，不进 git。SKU 是 `k11c-rk3566`，不能写成 `jetkvm-v2`：云会按那个型号推 RV1106 的系统。

## 换槽升级

把新编的 `boot.img`、`system.img` 放到板上 `/userdata`（或者给 http 地址），然后：

```sh
k11c-ab-update.py /userdata/system.img --boot /userdata/boot.img
```

脚本做这些事：

1. 从 `/proc/cmdline` 认出正在跑的槽，目标是另一个。目标分区是当前 `root=` 或已挂载时直接拒绝。
2. 写入 `system_<另一槽>`，丢掉页缓存后读回来比对 sha256。`e2fsck`、`resize2fs`。
3. 把当前系统的 `/etc/k11c/cloud.json`、WiFi 配置、`/etc/dropbear` 主机钥匙、`/root/.ssh/authorized_keys` 拷进新系统，公网不用重新认领。不要的话加 `--no-keep`。
4. 写 `boot_<另一槽>`。不给 `--boot` 时拷贝正在用的 boot 分区，这时新系统里的模块必须和当前内核一致。
5. misc：新槽优先级 15、7 次尝试；当前槽优先级 14、successful。然后重启。不想马上重启加 `--no-reboot`。

新槽起来后 `k11c-ab-mark` 把它标成 successful。新槽连续 7 次没起来，U-Boot 回到旧槽。

## 已验证

- **2026-12-04**，镜像 sha256：`update.img` `589b3b26…`、`boot.img` `e070a011…`、`system.img` `579aff0a…`（版本戳 `opi-cm4-br 2026-12-04 60dbb30-dirty 5.10`）。已拷到 `D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-ab-20261204-fix-wifi.img`。
- 上板走的是换槽升级，不是整包烧录：先 B→A 写入本镜像（`k11c-ab-update.py`），A 起来后再 A→B 写回。两个槽现在都是这份构建，misc 里两槽都 `successful`。
- **开机即跑**（A、B 槽各验过一轮）：WiFi 自动连上（AP6256，`Final fw_path=/fw_bcm43456c5_ag.bin` 加载成功）；`k11c-gadget`/`k11c-fakevo`（60fps）/`k11c-gw`(:8001)/`k11c-kvm`(:8000)/`k11c-cloud` 全部 active；Windows 枚举出 HID 键盘 + 绝对鼠标 + ttyGS0 串口（`1d6b:0104`）；局域网 `http://<板子IP>:8000` 返回 200；公网 cloud 持续转发循环。
- **A/B**：`k11c-ab-mark` 每次开机把当前槽标 successful（misc 偏移 2048，魔数 `\0AB0`）；连续失败 7 次会由 U-Boot 自己退回另一槽（A 槽早期构建就这么回退过，机制有效）。
- `clm_bcm43456c5_ag.blob` / `config.txt` 的 `error -2` 无害——可选文件，缺了不影响 WiFi。
- **2026-12-04 晚补**：`k11c-wifi-pm.service` 开机关掉 wlan0 省电（bcmdhd 默认开）。之前局域网 ping 平均 20ms、抖到 50ms，鼠标拖影明显；关掉后 3~6ms、最大 9ms。板上没有 iw/iwconfig，脚本用 python3 的 `SIOCSIWPOWER` ioctl。
- **局域网要用本地页 `http://<板子IP>:8000`**，它是板内 `k11c-gw(:8001)` 的 host candidate 直连（SDP 里 `192.168.31.112 typ host`），鼠标走 `hid-unreliable`。`app.jetkvm.com` 即使两端都在同一局域网，ICE 仍然协商公网反射地址（实测 `stun.cloudflare.com` + 公网 IP），鼠标不会跟手。
- **2026-12-04 干净构建验证通过**：GitHub 全新 clone（`19092f6`）按「编译」一节一条命令跑到 `BUILD_EXIT=0`，出 `update.img`（sha256 `d74e02ce…`，版本戳 `19092f6-dirty`——因为验证时两个修复还没提交，提交后拉取不会再带 -dirty）。过程中修了两个只有干净树才会暴露的坑（均已提交）：tuna/ustc 对 GNU 包 403 导致 host-make 下载失败（defconfig 覆盖回 `ftpmirror.gnu.org`）、干净树缺 `kernel/.config` 导致 `20-info.sh` 收尾失败（build.sh 放入 5.10 的真件）。注意：`tuna`/`ustc` 镜像会对 GNU 源码包间歇性 403，失败就重跑 `build.sh`（增量续传，已下载的包不会重来）。
- 未验证：micro HDMI 真机出画面（fakevo 以 headless 模式验的，编码 60fps 正常）、蓝牙（未开）。

## 已知限制

- `overlay/opt/k11c-kvm/k11c-cloud`、`k11c-gw` 是预编译的静态 Go 程序，源码在 `26_k11c_kvm/board/cloudkvm`，不在本目录。
- 蓝牙没开（SDK 的 wifibt 已关，也没有 `hciconfig`）。
- 公网鼠标卡顿和网络有关：两层 NAT 加手机流量时会走 Cloudflare 的 TCP 中继。要改善得在路由器上做端口映射或 DMZ，或者自建国内 TURN。
