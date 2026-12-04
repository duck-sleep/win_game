# 19 香橙派 CM4 跑 JetKVM（Buildroot）——给执行模型的闭环工单

> 读者：执行模型。11 月的 T0–F3 是当时的工单，下面 §1 起是历史，不要按「现在只剩 F0」做。
> **2026-12-04 中午：已收口，本节以下历史仅供考古。** 最终状态见 `opi-cm4/README.md`「已验证」和 `03_ai的记忆_和skill\00_START_新会话入口.md`。

## 2026-12-04 收口（取代下面的旧状态）

- WiFi 根因：内置 bcmdhd 的 `dhd_conf_set_path_params`（`DHD_REQUEST_FW_PATH`）会剥掉 .config 路径的目录、按芯片改名为 `/fw_bcm43456c5_ag.bin`+`/nvram_ap6256.txt`，固件必须平铺在 `/usr/lib/firmware/`。旧诊断「驱动请求落在根目录所以镜像里没有」成立，修复即平铺安装。
- 修复构建（update.img sha256 `589b3b26…`）已用 `k11c-ab-update.py` 走 **B→A→B 双向换槽上板验证**：WiFi 自动连、USB 键鼠（Windows 枚举 `1d6b:0104`）、`:8000` 网页、公网 cloud、`k11c-ab-mark` 两槽 successful 全过。dmesg 里 `/config.txt`、`/clm_*.blob` 的 error -2 无害（可选文件）。
- 已提交并推 GitHub：`453ca5c`（构建+A/B）+ `19092f6`（记忆）。整包在 `D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-ab-20261204-fix-wifi.img`。
- 遗留：HDMI 真机出画面未验（fakevo headless 60fps 已验）、蓝牙未开、公网鼠标卡顿（两层 NAT，等用户选端口映射/自建 TURN）、VM 干净 clone 编译验证后台进行中（`opi-clean` tmux）。
- 板子现状：跑 B 槽（两槽同为 2026-12-04 构建），WiFi IP `192.168.31.112`，SSH root（密码 123 / 密钥 id_ed25519），串口 COM14 1500000。

## 2026-12-04 当前状态（接手先读）

> ⚠️ **本节已过时（中午收口时作废）**：「WiFi 没起来」「不要烧 update.img」「还没做」全部已被上面的收口解决。留档仅供考古。

用户要求重查香橙派仓库，认为之前做得敷衍。审查后改了构建和 A/B，在虚拟机编过、在板上把新系统写进 A 槽并启动。**改动都还没提交。WiFi 没通，不要把这次的 `update.img` 拿去整包烧。**

### 板子现在

- 正在跑 **A 槽**（新镜像）。U-Boot：`A/B-slot: _a, successful: 0, tries-remain: 7`。内核 `5.10.160-rockchip-rk356x`，cmdline `android_slotsufix=_a`，`root=` 指向 `system_a`（`mmcblk0p6`）。
- 版本戳：`opi-cm4-br 2026-12-04 60dbb30-dirty 5.10`。`60dbb30-dirty` 是因为虚拟机上的源是 `60dbb30` 再叠了未提交补丁，不是仓库 HEAD 的干净构建。
- **WiFi 没起来。** dhd 日志：`Final fw_path=/fw_bcm43456c5_ag.bin`、`Final nv_path=/nvram_ap6256.txt`，接着 `Direct firmware load ... error -2`，`Failed to download binary to the dongle`。所以这套系统现在多半没有 `192.168.31.110`。调试仍走 **COM14 / 1500000**。
- 换槽前从旧系统拷进了 A 槽：`/etc/k11c/cloud.json`、WiFi 配置、`/etc/dropbear` 主机钥匙。公网令牌还在，只是没网，云连不上。
- **B 槽**是换槽前那套 12-02 系统，misc 里优先级 14、successful=1。它能连 WiFi、之前公网和虚拟码流是手动拉起来的。A 槽若被标成 successful，U-Boot 不会自己退回 B。要回去就改 misc：把 B 的优先级调到 15、A 调到 14，再重启。A 若一直没被标 successful，再失败几次也会自己退回 B；不要为了试 WiFi 连续重启把 7 次试完。
- 重启后有一条修固件的串口命令被打断，**不知道有没有执行**。下一次先在串口上看 `ip addr` 和 `ls /lib/firmware /fw_bcm43456c5_ag.bin`，不要假设固件已经拷上。

### 这次镜像（有 WiFi 毛病，先别烧整包）

虚拟机 `/home/rk/opi-fresh/work/images/`，`check-image.sh` 是 `CHECK_OK` 之后才打包的：

| 文件 | sha256 |
|---|---|
| boot.img | `3ffc825936fc9e06a7564cc6ec67ea5875ff0a06d9c72482a4d38b385f53cd41` |
| system.img | `6bccddd1b38fa7af436457b397a45c0889a1b3e729e8a60fe9fa8b58fb8f09c6` |
| update.img | `1e221d1cc47fb07cf354e1acec3663c3c95f971854b1796ed0fe097c3aebb185` |

板上 A 槽的回读和前两个哈希一致。`update.img` 只在虚拟机上，没拷到 `D:\02_baidu\自建镜像`。Windows 临时目录里曾有 boot/system 副本；给板子传文件的 8008 端口已关掉（那个目录里有 `cloud.json`，不能开着）。

### 仓库里改了、还没 commit 的

都在工作区，大部分已暂存。`k11c-ab-update.py` 是 `AM`：暂存的是第一版，**dropbear 软链接那个修复还在工作区，没进暂存，也没进 A 槽里的那份镜像**。

- `opi-cm4/build.sh` 重写：工作目录自包含（`$W/br`、`$W/dl`），不再写死 `/home/rk/k11c`，不再 `debugfs rdump` 再把所有属主改成 root。模块装到 `usr/lib`（merged `/usr`）。版本戳用日期加 git 短哈希。打包前跑 `check-image.sh`。
- `opi-cm4/check-image.sh`、`pack-updateimg.sh`：后者的产物路径改成参数，不再写到 `$HOME/opi-br-flash`。
- 香橙派板级文件从 `sdk/` 和 K11C 的 `bsp/patches` 挪到 `opi-cm4/sdk/`。K11C 的 series 已退回追加香橙派补丁之前。删了用不上的 6.1 设备树补丁。板级配置关掉 `RK_WIFIBT`，Buildroot 打开 `BR2_PACKAGE_PYTHON3_SSL`。
- `k11c-ab-mark.py`：misc 改走 `/dev/disk/by-partlabel/misc`，当前槽认 cmdline。旧脚本只找 `/dev/block/by-name/misc`，香橙派上没有这个目录，槽永远不会被标 successful。换槽前在旧系统上跑过，B 槽已标成 successful。
- `k11c-ab-update.py`：写空闲槽、回读 sha256、`e2fsck`、`resize2fs`、带走 cloud.json / WiFi / dropbear / `authorized_keys`、改 misc。板上这次就是用它把新系统写进 A 槽的。中途 `/etc/dropbear` 是软链接，`copytree` 报 `FileExistsError`；修了之后重跑成功。
- `device_cloud.py` 在有 `_ssl` 时自己换长期令牌；新增 `k11c-adopt.service`（没有 cloud.json 才听 :8010）。`k11c-grow.sh` 的 userdata/oem 也改成先找 `by-partlabel`。
- `overlay/etc/systemd/system-preset/10-k11c.preset`：否则 `preset-all` 会拆掉 wlan0 的 wpa 开机项。
- 删了 `assemble-5.10-firmware.sh`、`build-5.10-modules.sh`、`fix-uids.py`。早期 T1/T2/T3 报告挪到 `opi-cm4/history/`。`opi-cm4/history/t1/boot/`（内核和一堆 dtb）已从 git 索引拿掉并写进 `.gitignore`。
- `26_k11c_kvm/.gitignore` 新建，挡住 `cloud.json` 和 `wpa-*.conf`。还没 `git add`。
- **不要和这次混在一次提交里**：`26_k11c_kvm/board/cloudkvm/main.go`、`host/device_cloud.py`（公网 ICE 日志，更早的未提交改动），`bsp/scripts/check-l0.sh`（未暂存的本地改动）。

虚拟机源在 `/home/rk/opi-fresh/src`，停在 `60dbb30` 加上打进去的补丁，**没有**最后那次 dropbear 修复，也没有下面要改的固件路径。编译缓存和 `dl/` 在 `/home/rk/opi-fresh/work`。临时 sudo askpass 已确认删掉。

### 还没做

1. **改固件安装路径后重编。** `build.sh` 现在按 `.config` 的 `CONFIG_BCMDHD_*` 装到 `/usr/lib/firmware/cyw43455/`，文件名还是 `fw_bcm43455c0_ag.bin` / `nvram_ap6255.txt`。驱动要的是日志里的 `fw_bcm43456c5_ag.bin` 和 `nvram_ap6256.txt`。先读 `dhd_conf_set_path_params`，确认它到底从哪几个目录找，再改 `build.sh` 和 `check-image.sh`。旧系统 B 槽的 `/lib/firmware/fw_bcm43456c5_ag.bin`、`nvram_ap6256.txt` 是能用的那一对。
2. **在 A 槽上把 WiFi 先救活**（从 B 槽把那两个文件放到驱动真正找的位置，重启 wpa），确认拿到地址。这一步被打断了，先查再做，不要盲重跑。
3. 救活之后再编一版，用修好的 `k11c-ab-update.py` 写回空闲槽，或等用户烧新的整包。`opi-cm4/README.md` 的「已验证」还是占位，验证完再写。
4. 用户点头后再提交。提交范围只限这次香橙派构建和 A/B，不要带上 `26_k11c_kvm` 里更早的改动，不要带 `cloud.json`、WiFi 密码、`authorized_keys`、镜像和 `dl/`。
5. 公网鼠标卡顿仍未处理：家里两层 NAT，手机走流量时会落到 Cloudflare 的 TCP 中继。用户还没选端口映射还是自建国内 TURN。
6. A 槽上的开机服务（gadget、fakevo、gw、kvm、cloud）这次只看到了内核和 WiFi 失败日志，**没有**在起来之后用 `systemctl` 对过。WiFi 通了再对。

### 不要再犯

- 香橙派没有 `/dev/block/by-name/`。`k11c-upgrade.sh` 走 recovery，这张 A/B 表没有 recovery，镜像里已去掉。
- 不要为了 WiFi 打开 `RK_WIFIBT`。那会把 6.1 内核编出来，再塞一个 vermagic 对不上的 `bcmdhd.ko`。5.10 的 bcmdhd 是编进内核的。
- 串口脚本不要在 `fiq>` 里发 `help` 再 `reset`。看到 `fiq_debugger` 提示就发 `console` 回到 shell。
- 板子上的 shell 是 `/bin/sh`。后台命令写成 `(nohup ... &)`，不要在 `&` 后面直接接 `;`。
- PowerShell 5.1 传给 ssh 的双引号会被吃掉。虚拟机上的脚本先写成文件、去掉 CRLF，再 scp。
- 用户烧整包；换槽这次是在已经跑着的系统上写另一槽，不是 RKDevTool 烧录。

---

---

## 0. 目标

让 **Orange Pi CM4（RK3566）+ CM4 BASE 底板** 干 K11C 现在干的事：

1. 底板 USB 口插电脑 → 电脑上出现 USB 键盘 + 鼠标（VID:PID `1d6b:0104`）。
2. 板子 micro HDMI 接电视 → 电视出 fakevo 测试画面（每秒 60 次翻页）。
3. 同时 H.265 编码 → 局域网 `http://板子IP:8000` 能看到画面、能键鼠。
4. （加分）公网 app.jetkvm.com 认领后显示 connected。

这次只验证**可行性**。允许用香橙派自己的内核（5.10.160）和设备树，**不移植**我们的 6.1 内核。JetKVM 这套用户态程序不改。

---

## 1. 已经确认的事实（不用再查）

### 1.1 硬件（来自原理图）

- 视频：核心板 HDMI 引到底板 micro HDMI（HDMI_TX、HPD、CEC 都接了）。
- USB 设备口：底板丝印 **“USB3-A Device”** 那个口走核心板 `USB_OTG0_DP/DM`，是唯一能模拟键鼠的口。其它 USB2/USB3 口是主机口，**不能**当设备。
- RK3566 的 OTG 控制器地址是 `fcc00000`，`k11c-gadget.sh` 就是按这个名字找 UDC 的。
- 有线网：RJ45。无线：核心板上 AP6256 模块。

### 1.2 香橙派软件来源

- 构建框架：<https://github.com/orangepi-xunlong/orangepi-build>（`next` 分支）。
- 板卡配置 `external/config/boards/orangepicm4.conf`：`BOARDFAMILY=rockchip-rk356x`，U-Boot defconfig `orangepi-cm4-rk3566_defconfig`，`BOOTFS_TYPE=fat`，GPT 分区表，版本 1.0.6。
- 家族配置 `rockchip-rk356x.conf`：legacy 内核分支 `orange-pi-5.10-rk35xx`（仓库 `orangepi-xunlong/linux-orangepi`），U-Boot 分支 `v2017.09-rk3588`。
- 官方镜像开机会启用 `usbdevice.service` 并装 `adbd`。**这说明官方 5.10 内核已经能把 OTG 口当设备用**，键鼠这条路大概率是通的。晚上会实测确认。

### 1.3 官方镜像（已下载）

```
D:\极速下载好的文件\Orange Pi Official\Image\RK3566\Orange Pi Compute Module 4\Linux\Ubuntu\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.7z
```

解压出两个文件：`Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.img`（4,315,938,816 字节）和同名 `.img.sha`。
只用 **jammy server**，不用桌面版（桌面会占 DRM，fakevo 抢不到显示）。

### 1.4 我们的 JetKVM 软件（K11C 上已验收）

源码：`D:\win_game_project\32_3566_upgrade\overlay\`

| 文件 | 说明 |
| --- | --- |
| `usr/local/sbin/k11c-gadget.sh` | configfs 装键盘 + 绝对鼠标 + ACM 串口；会先解绑别人占着的 UDC |
| `opt/k11c-kvm/k11c-gw`、`k11c-cloud` | aarch64 **静态**程序，任何 aarch64 Linux 都能直接跑 |
| `opt/k11c-kvm/vo/fakevo` | **动态**链接：libdrm + GStreamer + `mpph265enc`（Rockchip MPP）。K11C Buildroot 编的，不能直接拿到 Ubuntu 上跑 |
| `opt/k11c-kvm/kvm_server.py` | 网页 :8000，读 `/dev/hidg0`、`/dev/hidg1` |
| `etc/systemd/system/k11c-*.service` | 开机自启 |

服务启动命令（手动跑时照抄）：

```sh
/usr/local/sbin/k11c-gadget.sh
cd /opt/k11c-kvm/vo && ./fakevo --enc --seconds 0          # 电视出画面 + 编码到 127.0.0.1:5004/5005
/opt/k11c-kvm/k11c-gw --port 8001 --rtp-port 5004 --stats /var/log/k11c-webrtc-stats.log
python3 /opt/k11c-kvm/kvm_server.py --host 0.0.0.0 --port 8000 --no-mjpeg
```

只跑 `kvm_server.py` 网页能打开，但不会有视频，因为另外两个也要跑。

`k11c-ab-mark`（写 misc 分区）和 `k11c-grow`（按 `root=PARTUUID=` 扩容）在香橙派上找不到对应设备，会直接跳过，不用删。

### 1.5 能直接复用的东西

- K11C Buildroot 根文件系统：`D:\tmp\k11c-rootfs-ab.ext2`（213,602,304 字节，md5 `f2c1c97ec9c869e0b49e87cad7e7899e`）。用户态是 Rockchip SDK 2024.02 Buildroot 编的，带 systemd、python3、GStreamer、MPP、fakevo。
- 白天的试跑包：`D:\win_game_project\32_3566_upgrade\opi-cm4-今晚试跑\`（`check.sh`、`k11c-gadget.sh`、`opt/k11c-kvm/`、`晚上验.txt`）。**不要提交**。

### 1.6 构建机

- 虚拟机 `D:\rk_ubuntu\rk_ubuntu.vmx`，Ubuntu 22.04.5，6 核，16GB 内存，根分区还剩约 357GB。
- 登录：`ssh rk-vm`（= `rk@192.168.234.142`，已免密）。
- **sudo 要密码**，你没有。需要 root 的步骤见 T0。
- 已经装好 bsp README 里的编译依赖（git/make/bison/flex/dtc/mkimage/qemu-aarch64-static/fakeroot/sgdisk/e2fsprogs/rsync 都在）。没有 `7z`、`mtools`、`tmux`。
- `~/win_game` 在 `b3d9ced`，`~/k11c-build/baselines` 已经 fetch 过，**还没 apply、没编译**。
- Windows 上有 7-Zip：`C:\Program Files\7-Zip\7z.exe`。

### 1.7 当前执行进度与接棒记录（2026-11-27 起，2026-11-28 更新）

**一句话状态（2026-11-28）：T0–T5 离线交付已完成；用户已成功烧录官方 Ubuntu 1.0.6 并建立 SSH。E1 的安装、插件注册、真实 MPP 编码和桌面网页码流已通过；USB 尚未接到 Device 口，手机画面待确认，因此 E1 未最终通过。路线 B 镜像未烧录。**

#### 已完成

| 任务 | 状态 | 产出/证据 |
| --- | --- | --- |
| T1 官方镜像拆解 | 已完成 | `32_3566_upgrade/opi-cm4/T1_官方镜像报告.md`、`cm4.dts` |
| T2 Ubuntu fakevo 与离线依赖 | 已完成离线构建/安装自检 | `32_3566_upgrade/opi-cm4/T2_Ubuntu构建报告.md`；试跑包见下表 |
| T3 路线 B 拼镜像 | 已完成 | `OPiCM4_buildroot-jetkvm-routeB-20261125.img`，只替换根分区，官方 GPT、U-Boot 原始区、FAT 启动分区保持不动 |
| T4 六项离线自检 | 已通过 | `32_3566_upgrade/opi-cm4/T3T4_路线B镜像报告.md`；根文件系统 `e2fsck -f -n` clean，QEMU Python/依赖冒烟通过 |
| T5 晚上试跑包与清单 | 已完成 | `32_3566_upgrade/opi-cm4-今晚试跑/`、`晚上验.txt` |
| E1 官方 Ubuntu 上板验收 | 部分通过 | 安装、`mpph265enc` 注册、60 帧硬件编码、桌面网页码流已通过；UDC 为空，HID 未验，手机画面待确认 |
| T6 新虚拟机全量编 K11C | 未做 | 可选任务，不是路线 B 镜像的前置条件 |

#### 本次已产出的包

1. **路线 B 原始整盘镜像（主产物）**

   ```text
   D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img
   D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img.md5
   ```

   - 大小：`4,315,938,816` 字节
   - MD5：`cc51927ef63e361e88d6511129345f6c`
   - SHA256：`d3ade8d5b091c331b154091cd09c6690d599009a05a6f1686c4fee0fe01f6a24`
   - 镜像格式：**原始 GPT 磁盘镜像（raw `.img`）**，不是 RKDevTool “Upgrade Firmware” 页需要的 `RKFW` 固件包。

2. **E1 官方 Ubuntu 试跑包**

   ```text
   D:\win_game_project\32_3566_upgrade\opi-cm4-今晚试跑\
   ```

   包含 `install-on-ubuntu.sh`、`check.sh`、`run-kvm.sh`、`k11c-gadget.sh`、`opi-jammy-mpp-gst.tgz`、98 个离线 `.deb`、aarch64 `fakevo-opi-jammy`、`k11c-gw`、`k11c-cloud`、网页文件和 `晚上验.txt`。

3. **官方原始镜像**

   ```text
   D:\极速下载好的文件\Orange Pi Official\Image\RK3566\Orange Pi Compute Module 4\Linux\Ubuntu\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.7z
   D:\tmp\opi\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.img
   ```

   后者解压后 SHA256：`9f332a11952c7a0b962e5e17dd9a522ad5529e45a7a617767b81d6a7d12914d6`。E1 只烧 jammy server，不烧桌面版。

#### 2026-11-28 E1 已执行部分

- 板子已烧官方 Ubuntu 1.0.6，内核 `5.10.160-rockchip-rk356x`，串口和 SSH 均可用；本次 SSH 地址为 `192.168.31.110`。
- 初版试跑包安装时 98 个 `.deb` 和 MPP 都成功，但 tgz 漏了 `libgstrockchipmpp.so`，所以 `mpph265enc` 未注册。K11C Buildroot 现成插件又依赖 `GLIBC_2.38`，官方 Ubuntu 只有 2.35，不能直接复用。
- 已在 rk-vm 的官方 Ubuntu 22.04 根分区副本中重编插件：GStreamer 1.20.3、MPP 1.3.9、`rga=disabled`。最终 tgz SHA256 为 `3ae2c24432f7cf61e2382788e0f001ce61c6be102bbd2456a9b106b9eb38cdc0`，修复后插件 SHA256 为 `72ee6f7964f087ddd587c4914f974fa8000c0ca3fcdb4541767eea15ea820c96`。
- 板端重跑 `install-on-ubuntu.sh` 返回 0 并输出 `INSTALL_OK`；`dpkg --audit` 为空；`gst-inspect-1.0 mpph265enc` 显示 `Rockchip Mpp H265 Encoder`。
- 真实硬件编码命令返回 0：60 帧、640x480、60 fps 的测试源经 `mpph265enc` 产出 287120 字节 H.265，SHA256 为 `ed2ef6f35aed33f16ff4f3c99c7f754f02b0af4850bae5e997a11f4f9172edce`。
- `check.sh` 原来带 CRLF，板子 shell 语法检查失败；已统一为 LF 并重新上传，`sh -n` 通过。
- 无头 1080p60 测试发现旧版 MPP 插件在成功提交帧后没有销毁调用侧 `MppFrame`，默认 1024 fd 上限约 16 秒耗尽。已按 Buildroot 新版 `gstmppenc.c` 的生命周期写法修正；修复后 40 秒采样 fd 稳定在 34–36，连续运行 151 秒仍为 35，`Too many open files` 为 0。
- `h265parse` 所需 `libgstvideoparsersbad.so` 与 `libgstcodecparsers-1.0.so.0*` 已补进 tgz；安装脚本现在同时检查 `mpph265enc` 和 `h265parse`。`run-kvm.sh --stream-only` 可在没有 HDMI、没有 UDC 时只验远程码流。
- 桌面浏览器打开 `http://192.168.31.110:8000` 已看到彩条和跳动数字；2026-11-28 02:22 UTC 复核为 H265、1920x1080、60 fps、页面丢帧 0、缓冲 8.4 ms。网关累计 `lost=2`，在 02:21:57–02:22:01 复核窗口内没有增长。截图：`32_3566_upgrade/opi-cm4-今晚试跑/T2-E1-stream.png`。
- 当前 `/sys/class/udc` 仍为空、extcon 为 USB-HOST，HDMI 为 `disconnected`。远程合成码流不依赖 HDMI；USB HID 仍需把电脑接 **USB3-A Device** 口并用 USB A-A 数据线后再验。手机首次连接被电脑网页的单会话 `/offer` 挤掉；电脑页已关闭，手机重试待确认。
- 证据：`32_3566_upgrade/opi-cm4-今晚试跑/T2-E1-board-verification.txt`、`T2-E1-stream.png`、`T2-plugin-rebuild.log`；详细结论见 `32_3566_upgrade/opi-cm4/T2_Ubuntu构建报告.md`。

**E1 当前判定：无头编码与网页码流子项通过；USB HID 未通过/未测，手机画面待确认，因此 E1 还不是最终通过。**

#### 2026-11-27 RKDevTool 加载失败排查结论

用户实际操作发生在 **Upgrade Firmware → 选择文件** 阶段，工具立即报 `invalid tag of firmware` / `Loading firmware failed`；还没有到枚举设备或执行烧录。

已核对：

- 路线 B 镜像大小、MD5、SHA256 与交付记录完全一致，Windows 拷贝没有损坏。
- 文件头 offset 0 是 MBR 启动区，offset 510 是 `55 aa`，offset 512 是 `EFI PART`；没有 `RKFW`、也没有 `RKAF`。
- GPT header CRC 正确（header size 92，stored/calculated 均为 `ca1745da`）。
- 路线 B 与官方原始镜像同为 raw GPT 格式。
- 主 GPT 前 30 MiB 的预启动区域完整比较 `31,457,280` 字节，零差异。
- 1 GiB FAT 启动分区完整 SHA256 均为 `f52cb1d3fc26f2853eb9cc3bbb80f0271fcf0584564f9a8ac21443ac98214c71`。
- 之前能被 RKDevTool “Upgrade Firmware” 正常加载的 K11C 包 `K11C_v12_buildroot-kvm-20261108-build1.img` 首 4 字节是 `RKFW`。这就是“旧包能选、这个包不能选”的格式差异。
- 截图里的 `No Devices Found` 是另一件事，不能解释文件打开阶段的 `invalid tag`。

**结论：目前证据不支持“路线 B 镜像内容做坏了”。失败点是给 raw `.img` 选了 “Upgrade Firmware” 入口。** 但这不等于已经做出一个可直接用 “Upgrade Firmware” 烧录的安全 `RKFW` 包。

#### 2026-11-27 复核（第二个模型）：为什么打不开、下一步怎么烧

**打不开的原因确认了：入口选错，镜像本身没证据说坏。**
RKDevTool 的 **Upgrade Firmware** 页只认瑞芯微打包好的固件（文件头 `RKFW`，K11C 那个包就是）。
路线 B 镜像和香橙派官方镜像一样，是**整盘原始镜像**（开头是 GPT 分区表），只能走 **Download Image** 页，按地址 0 整盘写。

**上一版写的"缺香橙派官方 loader 所以卡住"不成立**，以下是 11-27 实测证据：

| 项 | 实测 | 说明 |
|---|---|---|
| 可用的 loader | rk-vm 上 `~/k11c-build/tree/u-boot/rk356x_spl_loader_v1.25.114.bin`，481728 字节，md5 `87332d4595288e29a3afcc4385dc1de7`，文件头 `LDR ` | `tree/output/firmware/MiniLoaderAll.bin` 就是指向它的链接 |
| 它是哪颗芯片的 | 由 `rkbin/RKBOOT/RK3566MINIALL.ini` 生成：DDR 初始化 `rk3566_ddr_1056MHz_v1.25.bin` + 下载程序 `rk356x_usbplug_v1.17.bin` | ini 里 `CHIP_NAME=RK3568` 是整个 RK356x 家族共用的标记，**K11C 本身就是 RK3566**，一直用它烧 |
| 烧完以后板子用谁的启动代码 | 官方镜像和路线 B 镜像在扇区 64 都带着**香橙派自己的** idbloader（DDR V1.10 + `U-Boot SPL 2017.09-orangepi`） | 整盘从地址 0 写，镜像会覆盖启动区。loader 只在烧录时跑在内存里，**不会留在板子上** |
| 镜像分区 | 两个分区：`bootfs` FAT 1 GiB（扇区 61440 起）、`rootfs` ext4 3 GiB；总 4315938816 字节 | 跟 T1 报告一致 |

**硬件上要注意的三件事**（底板原理图 `OPi_CM4_Base_board_SCH.pdf`）：

1. **底板 Type-C 只供电**，不能烧录。烧录走 **"USB3-A Device"** 那个口，它是 **USB-A 母座**，要一根 **USB 公对公（A-A）数据线** 接电脑。
2. 底板有三个按键：**BOOT**（按住上电 = 进 MASKROM 烧录模式）、**RECOVERY**（eMMC 里已有能跑的 U-Boot 时，按住上电进 LOADER 烧录模式）、**RESET**。
3. 有 **TF 卡槽**：整盘镜像也可以直接用 balenaEtcher / Rufus 写到 TF 卡启动，完全不经过 RKDevTool（备用路线，见 F 节）。

之前截图里的 `No Devices Found` 是**另一件事**：板子没进烧录模式，或者线没接在 A 口上。和"打不开文件"无关，两件都要解决。

**结论**：不用再找香橙派官方 loader，烧录步骤按 §3B（F0–F3）做。原始路线 B 镜像不动，不另做 `RKFW` 封装。

---

## 2. 路线

**路线 A（晚上第一次上电，验硬件）**：烧香橙派官方 Ubuntu，把我们的程序拷上去手动跑。这一步只证明这块板子的 USB 设备口、HDMI、编码器能用。

**路线 B（本工单主产出，晚上第二次烧）**：“香橙派启动链 + 我们的 Buildroot 根文件系统”。

- 保留官方镜像的 GPT、U-Boot、FAT 启动分区（5.10 内核、设备树、uInitrd、boot.scr、orangepiEnv.txt）不动。
- 只把根文件系统分区换成 K11C Buildroot rootfs，再补上官方的 `/lib/modules/5.10.160*` 和 `/lib/firmware`。
- 不编内核、不编 U-Boot，白天就能拼出来。

**路线 C（已开始，先做固件，Buildroot 整包往后放）**：路线 B 的键鼠和网页已经通过。下一步把分区改成和 K11C 一样的 A/B，让别人 `git pull` `32_3566_upgrade` 就能拿到同一份定义。

这块板的 eMMC 实测 `mmcblk0` 为 `15269888` 个扇区（约 7.3GB）。K11C 的双槽布局放得下，userdata 大约剩 3GB，不是 K11C 上的 10GB。分区表：`sdk/device/rockchip/.chips/rk3566_rk3568/parameter-opi-cm4-ab.txt`。U-Boot 打开 A/B 的片段：`sdk/u-boot/configs/opi-cm4-ab.config`（`CONFIG_ANDROID_AB=y`，和 `k11c-ab.config` 同一写法）。

现在这份香橙派 U-Boot（2017.09）只认 `root=UUID=`，不读 `misc`，所以**还不能**拿 K11C 的切槽步骤直接烧。固件这一步要编一份带 `CONFIG_ANDROID_AB` 的 U-Boot，启动时按 `misc` 改 `root=`，`boot_a` / `boot_b` 放内核。Buildroot 根文件系统继续用现在已经在跑的那份，先分别写入 `system_a` 和 `system_b`，不在这一步重编 Buildroot。

验证不走 WiFi ADB。这版没有 ADB，USB 是键鼠和串口。和 K11C 一样：用 SSH（`192.168.31.111`）或 COM17 看 `/proc/cmdline` 里的槽位，以及新槽里的 `/etc/k11c-release`。升级包用 `scp` 传到 `userdata` 再写入空闲槽。

**已知风险**：路线 B 里，MPP 用户态库来自 6.1 SDK，内核是 5.10。Rockchip 的 `mpp_service` 接口一般兼容，但没实测过。如果路线 A 能编码、路线 B 不能，问题就在这里，处理办法见 T3 的“卡住怎么办”。

---

## 3. 任务（白天：T0–T5；晚上：E1–E2）

### T0 准备（5 分钟）

1. 确认构建机在线：`ssh rk-vm "echo OK; df -h / | tail -1"`。
2. **问用户要 `rk` 用户的 sudo 密码。** T1–T3 要挂载镜像，必须有 root。
   - 拿到密码以后，一次性免密（用户同意后再做）：`echo '<密码>' | sudo -S sh -c 'echo "rk ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/rk && chmod 440 /etc/sudoers.d/rk'`。
   - 密码**不要**写进任何文件、文档或提交。
   - 用户一时回不了：先做 T1 里不要 root 的部分（Windows 上用 7z 只读看分区和文件），T2/T3 等密码。
3. 装缺的工具：`sudo apt-get install -y mtools tmux p7zip-full`。

**验收**：`ssh rk-vm "sudo -n true && echo SUDO_OK"` 输出 `SUDO_OK`。

### T1 拆官方镜像，写报告（不需要板子）

目的：搞清楚官方镜像怎么启动、根分区是谁、USB 和视频相关的内核配置。路线 B 全靠这份报告。

步骤：

```powershell
# Windows
& "C:\Program Files\7-Zip\7z.exe" x "D:\极速下载好的文件\Orange Pi Official\Image\RK3566\Orange Pi Compute Module 4\Linux\Ubuntu\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.7z" -oD:\tmp\opi
Get-FileHash D:\tmp\opi\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.img -Algorithm SHA256
Get-Content D:\tmp\opi\*.sha       # 两者对上才往下
scp D:\tmp\opi\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.img rk-vm:~/opi/official.img
```

```sh
# 构建机。official.img 全程只读，不许改
cd ~/opi
sgdisk -p official.img
LO=$(sudo losetup -rfP --show official.img)
lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID,PARTUUID $LO
sudo mkdir -p /mnt/offboot /mnt/offroot
sudo mount -o ro ${LO}p1 /mnt/offboot      # 按 lsblk 实际的 FAT 分区号
sudo mount -o ro ${LO}p2 /mnt/offroot      # 按 lsblk 实际的 ext4 分区号
```

报告里要逐条回答（每条贴命令输出做证据）：

1. 分区表：几个分区、起止扇区、文件系统、LABEL、UUID、PARTUUID。第一个分区之前的原始区域（idbloader/U-Boot）从哪到哪。
2. 启动分区文件清单；`orangepiEnv.txt` 全文；`boot.scr` 的脚本内容（`dd if=boot.scr bs=72 skip=1 2>/dev/null`）。写清楚：用哪个 dtb、根分区怎么指定（`rootdev=UUID=...` 还是别的）、控制台是 `ttyS2,1500000` 还是 `ttyFIQ0`、有没有 uInitrd、overlay 机制（`overlays=` / `user_overlays=`、dtbo 放哪）。
3. 内核版本，`/mnt/offroot/lib/modules/` 下的目录名，大小。
4. 内核配置（`/mnt/offboot/config-*` 或 `/mnt/offroot/boot/config-*`）里这些项的值：`CONFIG_USB_DWC3*`、`CONFIG_USB_GADGET`、`CONFIG_USB_CONFIGFS*`（尤其 `_F_HID`、`_ACM`）、`CONFIG_USB_LIBCOMPOSITE`、`CONFIG_DRM_ROCKCHIP`、`CONFIG_ROCKCHIP_MPP*`。`=m` 的要写模块名。
5. 设备树：`dtc -I dtb -O dts <那个dtb> > cm4.dts`，找 `usb@fcc00000`，写出 `dr_mode`、`status`、有没有 `usb-role-switch`；找 HDMI 节点的 `status`。
6. `usbdevice.service` 和它调用的脚本全文：官方怎么把 OTG 口切成设备、用的是 configfs 还是别的。
7. WiFi/蓝牙：`/etc/modules`、`/etc/modules-load.d/*`、`/etc/modprobe.d/*` 里跟 `bcmdhd`/`dhd`/`brcm` 有关的行；`/lib/firmware` 下对应固件文件名、目录总大小。
8. 官方系统里有没有 MPP 和 GStreamer 的 Rockchip 插件：`ls /mnt/offroot/usr/lib/aarch64-linux-gnu/ | grep -i -E 'mpp|rga|gstrockchip'`，`ls /mnt/offroot/usr/lib/aarch64-linux-gnu/gstreamer-1.0/ | grep -i mpp`，`grep -r -l -i rockchip /mnt/offroot/etc/apt/`（记下香橙派自己的 apt 源）。
9. 结论一句话：路线 B 要不要额外加 dtbo 改 `dr_mode`。规则：`dr_mode` 是 `otg` 或 `peripheral`，并且第 6 条里官方确实用它做 adb → **不用加**；是 `host` → 要加（写进 T3）。

产出：`D:\win_game_project\32_3566_upgrade\opi-cm4\T1_官方镜像报告.md`（目录不存在就建），附 `cm4.dts`。

**验收**：9 条都有答案和证据；看不出来的写“未知 + 原因”，不许猜。做完 `sudo umount /mnt/offboot /mnt/offroot; sudo losetup -d $LO`。

### T2 给官方 Ubuntu 编 fakevo（路线 A 用）

目的：晚上在官方 Ubuntu 上直接有能跑的 fakevo，不在板子上现编。

步骤（构建机，在官方根文件系统的**副本**里 chroot，不动 official.img）：

```sh
cd ~/opi
cp official.img work-a.img
LO=$(sudo losetup -fP --show work-a.img)
sudo mkdir -p /mnt/wa && sudo mount ${LO}p2 /mnt/wa          # 按 T1 的分区号
sudo cp /usr/bin/qemu-aarch64-static /mnt/wa/usr/bin/
sudo cp /etc/resolv.conf /mnt/wa/etc/resolv.conf
for d in dev dev/pts proc sys; do sudo mount --bind /$d /mnt/wa/$d; done
sudo chroot /mnt/wa /bin/bash
# chroot 里：
apt-get update
mkdir -p /root/debs
apt-get install -y --download-only -o Dir::Cache::archives=/root/debs \
  build-essential pkg-config libdrm-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
  gstreamer1.0-tools gstreamer1.0-plugins-base gstreamer1.0-plugins-good python3
apt-get install -y build-essential pkg-config libdrm-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
  gstreamer1.0-tools gstreamer1.0-plugins-base gstreamer1.0-plugins-good python3
gst-inspect-1.0 mpph265enc | head
```

- `mpph265enc` 有：直接编 fakevo。
- 没有：先在香橙派 apt 源里找（`apt-cache search mpp`、`apt-cache search gstreamer1.0-rockchip`），有就装，并把 .deb 也下进 `/root/debs`。
- 源里也没有：用 `~/k11c-build/baselines/external-mpp` 和 `external-gstreamer-rockchip` 在 chroot 里编（mpp 用 cmake，gst-rockchip 用 meson），装到 `/usr`，再把装出来的文件打成 `opi-jammy-mpp-gst.tgz`。

编 fakevo（chroot 里，源码从 Windows 拷进去）：

```sh
gcc -O2 -Wall -Wextra -o fakevo-opi-jammy fakevo.c \
  $(pkg-config --cflags --libs libdrm gstreamer-1.0 gstreamer-app-1.0 gstreamer-allocators-1.0 gstreamer-video-1.0)
```

退出 chroot，按挂载的反序 `umount`，再 `losetup -d`。

产出放到 `D:\win_game_project\32_3566_upgrade\opi-cm4-今晚试跑\`：

- `opt/k11c-kvm/vo/fakevo-opi-jammy`
- `debs/`（离线装包用的全部 .deb），需要的话加 `opi-jammy-mpp-gst.tgz`
- `install-on-ubuntu.sh`：`dpkg -i debs/*.deb`（有 tgz 再 `tar -C / -xzf`，然后 `ldconfig`），最后 `gst-inspect-1.0 mpph265enc | head -3`

**验收**（chroot 里做）：

- `file fakevo-opi-jammy` 显示 aarch64。
- `ldd fakevo-opi-jammy` 没有 `not found`。
- `gst-inspect-1.0 mpph265enc` 能打出元素信息。qemu 下这一条失败的话，写清楚报错，留到晚上 E1 在板子上确认，不算 T2 失败。

### T3 拼路线 B 镜像（本工单主产出）

原则：**只换根分区的内容**，GPT、U-Boot、启动分区一个字节都不改；根分区的 UUID 和 LABEL 保持跟官方一样。

```powershell
# Windows
scp D:\tmp\k11c-rootfs-ab.ext2 rk-vm:~/opi/k11c-rootfs-ab.ext2
```

```sh
# 构建机
cd ~/opi
md5sum k11c-rootfs-ab.ext2                # 必须是 f2c1c97ec9c869e0b49e87cad7e7899e
cp official.img opi-br.img
LO=$(sudo losetup -fP --show opi-br.img)
LOO=$(sudo losetup -rfP --show official.img)
ROOTP=2                                   # 按 T1 的实际根分区号
UUID=$(sudo blkid -s UUID -o value ${LO}p$ROOTP)
LABEL=$(sudo blkid -s LABEL -o value ${LO}p$ROOTP)
sudo mkdir -p /mnt/offroot /mnt/br /mnt/new
sudo mount -o ro ${LOO}p$ROOTP /mnt/offroot
sudo mount -o loop,ro k11c-rootfs-ab.ext2 /mnt/br
sudo mkfs.ext4 -F -U "$UUID" -L "$LABEL" ${LO}p$ROOTP
sudo mount ${LO}p$ROOTP /mnt/new
sudo rsync -aHAX /mnt/br/ /mnt/new/
```

然后在 `/mnt/new` 里做这些改动（每条都要在报告里写做了什么）：

1. 内核模块换成 5.10：删掉 `lib/modules/` 下的 6.1 目录，`rsync -aHAX /mnt/offroot/lib/modules/ /mnt/new/lib/modules/`。
2. 固件：`rsync -aHAX /mnt/offroot/lib/firmware/ /mnt/new/lib/firmware/`（合并，不删已有的）。
3. WiFi 模块自动加载：把 T1 第 7 条找到的 `modules-load.d` / `modprobe.d` 配置拷过来。官方是写在 `/etc/modules` 的，就改写成 `etc/modules-load.d/opi-wifi.conf`，因为 Buildroot 的 systemd 不读 `/etc/modules`。
4. 关掉 K11C 专用的 WiFi 初始化：`ln -sf /dev/null etc/systemd/system/wifibt-init.service`（它会去加载 K11C 的 WiFi 驱动）。`wpa_supplicant` 和 `dhcpcd` 保留。
5. 版本戳：`etc/k11c-release` 改成一行 `opi-cm4-br <日期> route-B`。
6. 只有 T1 第 9 条结论是“要加 dtbo”时才做：写一个 overlay，把 `usb@fcc00000` 设成 `dr_mode = "peripheral"`，用 `dtc -@` 编成 dtbo，按 T1 第 2 条查到的 overlay 机制放进**启动分区**并改 `orangepiEnv.txt`。这是唯一允许动启动分区的情况，要在报告里写出改了哪几个字节或哪几行。
7. 登录方式：检查 `etc/shadow` 里 root 那行和 `root/.ssh/authorized_keys`。两样都不能登录的话，把 `C:\Users\123456\.ssh\id_ed25519.pub` 写进 `root/.ssh/authorized_keys`（目录 700，文件 600）。只放在本地镜像里，**不提交**。
8. WiFi 账号：默认不写，晚上插网线。用户要求 WiFi 时再写 `etc/wpa_supplicant/wpa_supplicant-nl80211-wlan0.conf`（SSID 和密码均向用户确认），同样只放在本地镜像里。
9. `etc/k11c/cloud.json` **必须不存在**。新板子要重新认领。

收尾：

```sh
sync
sudo umount /mnt/new /mnt/br /mnt/offroot
sudo e2fsck -f -n ${LO}p$ROOTP            # 必须 clean
sudo losetup -d $LO $LOO
md5sum opi-br.img
```

拷回 Windows：`D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-<日期>.img`，旁边放同名 `.md5`。

**卡住怎么办**：

- Buildroot 的 `/sbin/init` 不是可执行文件或链接断了：报告里写出来，不要改成 Ubuntu 的 init。
- 有人建议“顺便把 6.1 的 MPP 库换成 Ubuntu 的”：**不要**。先按原样出镜像，晚上测了再说。真不行的备选方案是用 T2 编出来的 mpp/gst 库替换，作为 B2 镜像另出一份，文件名带 `B2`。

### T4 离线自检路线 B 镜像

在构建机上只读挂载 `opi-br.img` 检查。每条贴输出：

1. `sgdisk -p` 和官方逐字一致。
2. 启动分区：`cmp` 官方 FAT 分区和新镜像 FAT 分区，必须一致（T3 第 6 条做过 dtbo 的除外，写清差异）。第一个分区之前的原始区域也 `cmp` 一致。
3. 根分区 UUID、LABEL 和官方一致；`e2fsck -f -n` clean。
4. 根分区里有：`lib/modules/5.10.160*`、`opt/k11c-kvm/{k11c-gw,k11c-cloud,kvm_server.py,vo/fakevo}`、`usr/local/sbin/k11c-gadget.sh`、`etc/systemd/system/multi-user.target.wants/` 下的 k11c 服务链接、`sbin/init`（能解析到 systemd）。
5. 根分区里**没有**：`etc/k11c/cloud.json`、6.1 的 `lib/modules/6.1*`。
6. qemu 冒烟：`sudo chroot <挂载点> /usr/bin/python3 -c 'print("py ok")'`，以及 `sudo chroot <挂载点> /bin/sh -c 'ldd /opt/k11c-kvm/vo/fakevo'` 没有 `not found`（需要时临时拷 `qemu-aarch64-static`，检查完删掉）。

产出：`D:\win_game_project\32_3566_upgrade\opi-cm4\T3T4_路线B镜像报告.md`。

**验收**：6 条全过。不过的写原因，不许跳。

### T5 更新晚上的包和清单

1. 改 `opi-cm4-今晚试跑\晚上验.txt`，写成 E1、E2 两段（内容按第 4 节），把 T2 的 `install-on-ubuntu.sh`、`fakevo-opi-jammy` 和第 1.4 节的四行启动命令加进去。
2. 写 `opi-cm4-今晚试跑\run-kvm.sh`：按顺序起 gadget → fakevo-opi-jammy → k11c-gw → kvm_server（前三个放后台，日志写 `/tmp/*.log`），开头先 `systemctl stop usbdevice adbd 2>/dev/null`。
3. 在 `check.sh` 里加三项输出：`cat /proc/cmdline`、`dmesg | grep -i -E 'dwc3|udc|fcc00000|hdmi|mpp' | tail -n 40`、`ls /dev/mpp_service /dev/rga 2>&1`。
4. 最后给用户的回复里只写：晚上烧哪两个文件、按什么顺序、看到什么算过、哪几样输出发回来。

**验收**：用户只看 `晚上验.txt` 就能做完 E1、E2，不用再问。

### T6（可选，后台跑，不挡路）新虚拟机全量编 K11C

在 `tmux` 里按 `~/win_game/32_3566_upgrade/bsp/README.md` 跑 apply + 四步 build.sh，证明新构建机能编，也给路线 C 留好树。编完对 L0/L1，结果写进报告。**不要烧、不要提交产物。**

---

## 3B. 烧录闭环（F0–F3）

> 顺序固定：**F0（AI，白天）→ F1（人，只进烧录模式不烧）→ F2（人，先烧官方镜像证明流程）→ E1 → F3（人，烧路线 B）→ E2**。
> 先烧官方镜像，是为了把"烧录流程对不对"和"路线 B 镜像对不对"分开：官方镜像都起不来，就是流程或硬件的问题，不用查路线 B。
> AI 只做 F0 和取证；**按键、插线、点"执行"都是人做**。

### F0 准备烧录套件（AI 做，不碰板子）

1. 建目录 `D:\02_baidu\自建镜像\OPiCM4_烧录套件\`。
2. 拉 loader：
   ```powershell
   scp rk-vm:~/k11c-build/tree/u-boot/rk356x_spl_loader_v1.25.114.bin "D:\02_baidu\自建镜像\OPiCM4_烧录套件\MiniLoaderAll_rk3566_v1.25.bin"
   Get-FileHash "D:\02_baidu\自建镜像\OPiCM4_烧录套件\MiniLoaderAll_rk3566_v1.25.bin" -Algorithm MD5
   ```
3. 核对两个镜像（不拷贝，只核对）：
   - 官方：`D:\tmp\opi\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.img`，SHA256 `9f332a11952c7a0b962e5e17dd9a522ad5529e45a7a617767b81d6a7d12914d6`；
   - 路线 B：`D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img`，MD5 `cc51927ef63e361e88d6511129345f6c`。
4. 在套件目录写 `烧录说明.txt`：把 F1、F2、F3 的"人要做"原样抄进去（用户晚上只看这一个文件），文件路径写全。
5. 在 Windows 上查烧录驱动：`Get-PnpDevice -ErrorAction SilentlyContinue | ? { $_.FriendlyName -match 'Rockusb|Rockchip' } | ft FriendlyName,Status,InstanceId`。
   K11C 烧过，驱动应该在；查不到就在说明里加一步"先运行 RK DriverAssitant 安装驱动"。

**验收**：
- loader MD5 = `87332d4595288e29a3afcc4385dc1de7`，前 4 字节是 `LDR `（`Format-Hex` 看）；
- 两个镜像哈希和上面一致；
- `烧录说明.txt` 存在，里面每个文件路径都真实存在（脚本 `Test-Path` 逐个查，贴结果）。

### F1 进烧录模式，让 RKDevTool 认到板子（人做，**这一步不烧**）

**人要做**：
1. 准备一根 **USB 公对公（A-A）数据线**。一头插电脑（优先机箱后面的 USB 口），一头插底板 **"USB3-A Device"** 口。底板 Type-C 接电源，先不上电。
2. 打开 `D:\02_baidu\win_x64_RKDevTool\...\RKDevTool.exe`。
3. **按住 BOOT 键**，给板子上电（或者按住 BOOT 时按一下 RESET），2 秒后松开 BOOT。
4. 看 RKDevTool 最下面一行：出现 **`Found One MASKROM Device`** 就停，告诉 AI。

**AI 取证**：`Get-PnpDevice -PresentOnly | ? { $_.InstanceId -match 'VID_2207' } | ft FriendlyName,Status,InstanceId`，应看到 `VID_2207&PID_350A`。

**验收**：RKDevTool 显示 MASKROM 设备，且 AI 看到 `VID_2207&PID_350A`。

**不行时**（按顺序试，每试一项告诉 AI 结果）：
- 换一根 A-A 线（很多 A-A 线只能充电）；换电脑上另一个 USB 口，优先 USB 2.0 口；
- 设备管理器里出现未知设备 → 运行 RK DriverAssitant 装驱动后重插；
- 改用 **RECOVERY 键**代替 BOOT 键再试一次（显示 `Found One LOADER Device` 也可以继续 F2）；
- 都不行 → 走 TF 卡备用路线（见本节末尾），并把现象写进 1.7。

### F2 先烧官方 jammy server 到 eMMC（人做，证明流程）

**人要做**（板子保持在 F1 的 MASKROM/LOADER 状态）：
1. RKDevTool 切到 **Download Image** 页（**不是** Upgrade Firmware）。
2. 在表格上右键，把已有的行全部删掉（那些是 K11C 的分区，不能用）。
3. 右键 → 添加两行，填成这样：

   | 勾选 | 地址 | 名字 | 路径 |
   |---|---|---|---|
   | ✔ | `0x00000000` | `Loader` | `D:\02_baidu\自建镜像\OPiCM4_烧录套件\MiniLoaderAll_rk3566_v1.25.bin` |
   | ✔ | `0x00000000` | `system` | `D:\tmp\opi\Orangepicm4_1.0.6_ubuntu_jammy_server_linux5.10.160.img` |

   名字一定要第一行写 `Loader`（工具靠这个名字认 loader），第二行随便。
4. 勾选 **Write by Address**（中文界面叫"强制按地址写"）。
5. 点 **Run**（执行）。4.3 GB 大约要几分钟。右边日志最后出现 `Download image ok` / 下载成功，板子会自己重启。
6. micro HDMI 接电视、网线接路由器，断电再上电（**不按 BOOT**）。A-A 线不用拔，E1 正要用它当键鼠口。

**验收**：
- RKDevTool 日志里依次有 `Download Boot ... Success`、写镜像进度到 100%、最后成功（截图发给 AI）；
- 电视上出现 Ubuntu 登录提示（`orangepicm4 login:`）；
- AI 在路由器 / `arp -a` 里找到板子 IP，能 `ssh root@<IP>`（官方默认密码 `orangepi`）。
- 过了就做 E1。

**不行时**：
- 日志报 IDBlock 被覆盖之类的提示，不让写 → 关 RKDevTool，在它的 `config.ini` 里把 `CLOSE_CHECK_IDB=` 改成 `CLOSE_CHECK_IDB=TRUE`，重开再从 F1 做；
- `Download Boot Fail` → loader 没跑起来：截图发给 AI，停下，不要换别的 loader 乱试；
- 写到一半失败 → 换 USB 口 / 换线，从 F1 重来；
- 烧成功但电视没画面 → 先查 E1 第 2 条接线；有 USB 转串口的话接底板 **UART** 三针（GND / TX / RX，1500000 波特率，可以用 K11C 那块 FT232），把开机日志发给 AI。

### F3 烧路线 B（人做，E1 通过之后）

和 F2 **完全一样**，只有第 3 步第二行的路径换成：
`D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img`

**验收**：日志成功；重新上电后按 E2 验。

**不行时**：
- F2 能起、F3 起不来 → 流程没问题，是路线 B 镜像的问题。接串口拿开机日志，看停在哪：U-Boot（启动分区）/ 内核（模块）/ init（Buildroot 根文件系统）。回 T3 查，**不要**改 F 节的流程。

### 备用路线：写 TF 卡（不经过 RKDevTool）

只在 F1 怎么都认不到板子时用。

1. 用 balenaEtcher 或 Rufus（选"DD 镜像"模式）把镜像写到一张 ≥ 8 GB 的 TF 卡，先写官方镜像。
2. TF 卡插底板卡槽，上电。
3. 如果 eMMC 里已经有能启动的系统，板子可能还是从 eMMC 起：这时**按住 BOOT 键上电**，让芯片跳过 eMMC，改从 TF 卡启动。（这一条按瑞芯微芯片的启动顺序推断，**未实测**，结果写回 1.7。）
4. 验收同 F2 / F3。

---

## 4. 晚上（用户做）

### E1 官方 Ubuntu 验硬件（路线 A）

1. 按 §3B 的 F1 → F2 把 jammy **server** 官方镜像烧进 eMMC（Download Image + Write by Address，**不能**走 Upgrade Firmware）。
2. micro HDMI 接电视，网线接路由，电脑接底板 **USB3-A Device** 口。
3. 登录后把 `opi-cm4-今晚试跑` 拷到 `/root/`，然后依次运行：`sh install-on-ubuntu.sh`、`sh check.sh`、`sh run-kvm.sh`。
4. 算过：
   - `check.sh` 里 `/sys/class/udc` 有名字，并且打出 `GADGET_OK`；Windows 设备管理器出现 `1d6b:0104` 的键盘和鼠标。
   - 电视出彩条和跳动的数字；`fakevo` 日志每秒 `flips` 约 60，`enc` 帧数在涨。
   - 电脑打开 `http://板子IP:8000` 能看到画面，键鼠能操作到电脑上。
5. 发回来：`check.sh` 全部输出、`/tmp/fakevo.log` 前 50 行、网页截图。

### E2 路线 B 镜像（我们的 Buildroot）

1. 按 §3B 的 F1 → F3 烧 `D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img`（MD5 必须是 `cc51927ef63e361e88d6511129345f6c`）。
2. 跟 E1 一样接线，**什么都不用手动运行**，开机自启。
3. 登录方式：网线 + `ssh root@板子IP`；或者用 Windows 上新出现的 USB 串口（ttyGS0，会自动登录）。
4. 算过：跟 E1 第 4 条一样；另外 `systemctl --failed` 里没有 `k11c-*`。
5. （加分）公网：板子上运行 `python3 /usr/local/sbin/device_cloud.py serve`，浏览器打开 `http://板子IP:8010` 点认领。拿到的 tempToken 几分钟就过期，要马上让 AI 换成正式令牌并写进 `/etc/k11c/cloud.json`（权限 0600），然后 `systemctl restart k11c-cloud`，日志出现 `connected` 就算过。
6. 发回来：`systemctl status 'k11c-*' --no-pager`、`journalctl -b -u k11c-fakevo --no-pager | tail -n 50`、`dmesg | grep -i -E 'mpp|dwc3|hdmi' | tail -n 40`。

### 结果怎么判

| E1 | E2 | 结论 |
| --- | --- | --- |
| 过 | 过 | 可行性成立，下一步做路线 C |
| 过 | 键鼠/网页过，编码不过 | 6.1 MPP 用户态库和 5.10 内核不兼容，出 B2 镜像（T3 卡住怎么办） |
| 过 | 起不来 | 看串口日志，多半是 init、根分区 UUID 或模块的问题，回 T3 查 |
| USB 不过 | — | 看 T1 第 5、6 条和 dmesg，加 dtbo 改 `dr_mode` 后重测 |
| HDMI 不过 | — | 看 `/dev/dri`、HPD、dmesg 里的 hdmi，先换线、换电视确认 |

---

## 5. 红线

- **不要烧录，也不要碰板子**。烧录只有用户晚上自己按 §3B 做；AI 只做 F0 和取证。
- 不要把路线 B 镜像硬包成 `RKFW` 去走 Upgrade Firmware；不要在 F2 失败时换别的来路不明的 loader 乱试。
- `official.img` 和 `D:\tmp\k11c-rootfs-ab.ext2` 只读，所有修改都在副本上做。
- 公网 SKU 沿用 `k11c-rk3566`，绝不能写 `jetkvm-v2`。
- 不提交、不推送：`cloud.json`、WiFi 密码、`authorized_keys`、sudo 密码、任何 `.img`/`.ext2`/`.deb`/`.tgz`、`buildroot/dl/`。
- 要提交文档或脚本时，**先问用户**；推 GitHub 之前也要先问；不许 `--force`。
- 不要改 `~/win_game` 里已有的 bsp 文件，路线 B 不进 bsp。
- 看不出来的就写“未知 + 原因”，不许编结论。卡住超过 30 分钟，停下来，把已有证据和下一步需要用户做什么告诉用户。

---

## 6. 交付清单与状态（2026-11-27，历史）

> 下面这些勾选停在 11 月底。12 月已经烧过 5.10 Buildroot、验过 A/B，并且在 12-04 把新系统写进了 A 槽。未做事项以文首「2026-12-04」为准，不要从这里的 F0 重新做。

- [x] `32_3566_upgrade/opi-cm4/T1_官方镜像报告.md` + `cm4.dts`
- [x] `32_3566_upgrade/opi-cm4/T2_Ubuntu构建报告.md`
- [x] `opi-cm4-今晚试跑/opt/k11c-kvm/vo/fakevo-opi-jammy`、`opi-jammy-mpp-gst.tgz`、`debs/`、`install-on-ubuntu.sh`、`run-kvm.sh`、`check.sh`、`k11c-gadget.sh`、`晚上验.txt`
- [x] `D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img` + `.md5`，哈希与构建记录一致
- [x] `32_3566_upgrade/opi-cm4/T3T4_路线B镜像报告.md`
- [x] 在当前工单 1.7 记录执行进度、镜像格式差异、产物路径和未解决项
- [x] 复核 RKDevTool 打不开的原因：入口选错；loader 用 rk-vm 上的 RK3566 通用 loader（1.7 末尾）
- [ ] F0 烧录套件：`D:\02_baidu\自建镜像\OPiCM4_烧录套件\`（loader + `烧录说明.txt`）
- [ ] F1 板子进 MASKROM，RKDevTool 认到（`VID_2207&PID_350A`）
- [x] F2 官方 jammy server 烧进 eMMC 并能登录 → E1（E1 安装/编码已过，接线项待补）
- [ ] F3 路线 B 烧进 eMMC → E2
- [ ] 可选：公网认领与 connected 验证
