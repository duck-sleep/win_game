# T3/T4 路线 B 镜像报告

- 日期：2026-11-25
- 产物：`D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-routeB-20261125.img`
- 大小：4,315,938,816 字节
- MD5：`cc51927ef63e361e88d6511129345f6c`
- SHA256：`d3ade8d5b091c331b154091cd09c6690d599009a05a6f1686c4fee0fe01f6a24`
- Windows 拷贝后重新计算，MD5/SHA256 与 VM 最终镜像一致。
- 原始镜像：`official.img`，SHA256 未变；所有写入都在 `opi-br.img` 副本上。
- 证据目录：`32_3566_upgrade/opi-cm4/t3t4/`。

## T3 构建过程

1. 校验 K11C 根文件系统源：`f2c1c97ec9c869e0b49e87cad7e7899e`，与任务书一致。
2. 复制官方镜像；在挂载前对副本与官方镜像做全文件 `cmp`，一致。
3. 使用 GPT p2 重建 ext4，保持 UUID `e749cedf-565c-460c-a506-e882749b00d8`、LABEL `opi_root`。
4. 从只读 K11C 根文件系统 rsync 到新 p2，再合并官方 5.10 模块与固件。

| 项目 | 实际改动 | 理由/结果 |
| --- | --- | --- |
| 内核模块 | 用官方 `lib/modules/5.10.160-rockchip-rk356x/` 全量替换根文件系统中的模块文件 | 源 rootfs 的模块目录没有版本子目录；替换后只保留官方 5.10 模块树 |
| 固件 | 官方 `lib/firmware/` 合并进根文件系统 | 保留 Buildroot 原有固件并补 AP6256 等固件 |
| WiFi 加载 | 不新增 `bcmdhd` 自动加载项 | T1 已证 `CONFIG_BCMDHD=y`、`CONFIG_BCMDHD_SDIO=y`；对内建驱动名执行 modprobe 会报 not found |
| K11C WiFi 服务 | `etc/systemd/system/wifibt-init.service` 软链到 `/dev/null` | 禁止加载 K11C 专用无线驱动；保留 wpa_supplicant/dhcpcd |
| 版本戳 | `etc/k11c-release` 写为 `opi-cm4-br 2026-11-25 route-B` | 标识本产物 |
| USB dtbo | 不加 | T1 已证官方 DTB 是 OTG 且官方 configfs ADB 可用；启动分区保持不变 |
| SSH | 保留原有 `authorized_keys`，目录 0700、文件 0600 | 已有密钥指纹与当前 Windows 公钥一致，无需写入新密钥 |
| 云配置与服务 | 确认 `etc/k11c/cloud.json` 不存在，并移除 `k11c-cloud.service` 的 multi-user 启动链接 | 程序在配置缺失时 `log.Fatalf` 退出，默认启用会造成重启循环；本地 KVM 只需四个服务。认领后执行 `systemctl enable --now k11c-cloud` |
| WiFi 账号 | 不写 | 晚上先用网线 |
| `/etc/fstab` | 移除 `PARTLABEL=oem` 和 `PARTLABEL=userdata` 两行 | 官方 GPT 没有这两个分区；保留会让 systemd 等待/报错。这是为避免路线 B 启动阻塞而做的必要副本内修正，原始证据见 `t3t4/t3-fstab-removed.txt` |

构建后未挂载状态执行 `e2fsck -f -n`，退出码 0，文件系统 clean。

## T4 六项离线验收

### 1. 分区表与官方一致：通过

`sgdisk -p` 去除仅有的镜像路径行后逐行比较一致，包括 Disk GUID、分区起止扇区、PARTUUID。主 GPT 所在的前 30 MiB 与备份 GPT 的最后 33 扇区也分别逐字节比较一致。

证据：`t3t4/sgdisk-official.txt`、`t3t4/sgdisk-new.txt`。

### 2. 启动分区与官方一致：通过

对整个 p1 FAT 分区执行块设备 `cmp`，退出码 0。没有 dtbo，没有改 `orangepiEnv.txt`、内核、uInitrd、boot.scr 或 DTB。

### 3. 根分区身份与文件系统：通过

```text
UUID=e749cedf-565c-460c-a506-e882749b00d8
LABEL=opi_root
TYPE=ext4
```

未挂载状态 `e2fsck -f -n` 退出码 0：

```text
opi_root: 5977/196224 files (0.2% non-contiguous), 114216/783867 blocks
```

证据：`t3t4/blkid.txt`、`t3t4/e2fsck.txt`、`t3t4/e2fsck-final.txt`（最终未挂载复检）。

### 4. 根文件系统必需内容：通过

- `lib/modules/5.10.160-rockchip-rk356x/` 存在。
- `opt/k11c-kvm/k11c-gw`、`k11c-cloud`、`kvm_server.py`、`vo/fakevo` 存在。
- `usr/local/sbin/k11c-gadget.sh` 存在且可执行。
- `multi-user.target.wants/` 下四个本地 KVM 服务链接齐全：gadget、fakevo、gw、kvm。
- `k11c-cloud.service` 单元文件保留但默认不启用；`etc/k11c/cloud.json` 不存在，避免无配置重启循环。公网认领后再启用。
- `sbin/init -> ../lib/systemd/systemd`，解析到 `/usr/lib/systemd/systemd`，目标可执行。
- `serial-getty@ttyGS0.service` 已启用，drop-in 使用 `agetty --autologin root ... 115200`，与 E2 的 USB 串口登录说明一致。
- `/usr/local/sbin/device_cloud.py` 存在，可供可选公网认领使用。

证据：`t3t4/root-files.txt`、`t3t4/login-check.txt`。

### 5. 不应存在的内容：通过

- `etc/k11c/cloud.json` 不存在。
- `k11c-cloud.service` 不在 multi-user 启动链接中。
- `lib/modules/` 下没有 `6.1*` 目录。
- 临时 QEMU 与 ldd 辅助文件已删除。

### 6. QEMU 冒烟：通过

在镜像 p2 副本内临时放入 `qemu-aarch64-static` 与 ldd 脚本，执行：

```text
py ok 3.11.8
```

`fakevo` 的 `ldd` 输出中 libdrm、GStreamer、RGA、libc 等依赖全部解析成功，没有 `not found`。测试后删除两个临时文件、sync、卸载并再次 fsck clean。

证据：`t3t4/qemu-smoke.txt`。

## 结论与未验证项

**离线构建及六项检查全部通过。** 路线 B 只替换了根分区内容；官方 GPT、U-Boot 原始区、FAT 启动分区和备份 GPT 保持逐字节一致。

**未验证（只能晚上上板）**：实际 OTG 枚举、HDMI 出图、60 fps、MPP 硬件编码、5.10 内核与 6.1 SDK MPP 用户态库兼容性、公网认领。若 E1 编码通过而 E2 编码失败，保留本镜像和日志，另做使用 T2 库的 B2 镜像，不直接覆盖本产物。
