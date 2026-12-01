# 香橙派 CM4：和 K11C 同一棵 Buildroot，打出能烧录的包

K11C 的源码树就是这份 `32_3566_upgrade`。香橙派 CM4（RK3566）在上面多了板级配置、分区表、U-Boot 片段和设备树。`git pull` 之后按下面做，产物是 RKDevTool **Upgrade Firmware** 能直接打开的 `update.img`。

这块板的 eMMC 约 7.3GB。分区布局和 K11C 的 A/B 表相同（uboot、misc、boot_a/boot_b、oem、system_a/system_b 各 2GB，剩下的是 userdata），只是型号字符串写成 RK3566。

## 仓库里多出来的文件

| 文件 | 作用 |
|---|---|
| `sdk/device/.../rockchip_rk3566_orangepi_cm4_buildroot_ab_defconfig` | 选这张板：设备树 `rk3566-orangepi-cm4`、分区表、`opi-cm4-ab`、主机名 `orangepi-cm4`、板载 WiFi `AP6256` |
| `sdk/device/.../parameter-opi-cm4-ab.txt` | A/B 分区表 |
| `sdk/u-boot/configs/opi-cm4-ab.config` | 在官方 `rk3566.config` 上打开 `CONFIG_ANDROID_AB` |
| `sdk/kernel-6.1/.../rk3566-orangepi-cm4.dts` | 设备树源文件，留在树里对照。烧录包不编这份 6.1 内核 |
| `sdk/buildroot/configs/rockchip_rk3566_opi_cm4_kvm_defconfig` | 和 K11C 同一套用户态，多盖一层版本戳 |
| `opi-cm4/rootfs-overlay/etc/k11c-release` | 版本戳 `opi-cm4-br 2026-11-30 ab1` |
| `opi-cm4/boot.its` | FIT 描述。官方 `boot.its` 里 `arch` 是空的，U-Boot 会报 Unsupported Architecture，这里写成 `arm64` |
| `opi-cm4/pack-updateimg.sh` | 用已经编好的内核和根文件系统打 RKFW |
| `bsp/patches/{kernel-6.1,device-rockchip,u-boot,buildroot}/` 里 `c-` 结尾新增的补丁 | `bsp/scripts/apply.sh` 会把上面这些文件打进重建出来的树 |

`patches/03-orangepi-cm4-dts-makefile.patch` 给「解官方 SDK 再 `git apply patches/`」那条老路用，只改设备树 Makefile。设备树文件本身在 `sdk/` 里，`cp -a sdk/. .` 会盖进去。

不放进仓库：`/etc/k11c/cloud.json`、填好的 WiFi 配置、`authorized_keys`、`update.img`。

## 内核是香橙派自己的 5.10.160

用户态是 K11C 那份 Buildroot。内核不是 SDK 里的 6.1。板上调通的是香橙派官方内核 **5.10.160-rockchip-rk356x**（`orangepi-xunlong/linux-orangepi`，分支 `orange-pi-5.10-rk35xx`，提交 `5b622f37c`），再加上 `opi-cm4/5.10-f_hid.patch`。根文件系统里的模块目录也是 `lib/modules/5.10.160-rockchip-rk356x`。6.1 的内核和这份模块对不上，烧进去起不来。

不要对这块板跑 `./build.sh kernel`。那条命令编的是 SDK 的 6.1.141。

2026-12-01 用这棵 5.10 树编完模块、装进 Buildroot 根文件系统后打出来的包：

```text
D:\02_baidu\自建镜像\OPiCM4_ab-buildroot-5.10.img
MD5 3ae0b7ee5750292efb19138f933377f8
```

内核 `Linux version 5.10.160-rockchip-rk356x`，版本戳 `opi-cm4-br 2026-12-01 5.10`。这包还没在板子上启动过。

已经在跑的烧录包：

```text
D:\02_baidu\自建镜像\OPiCM4_ab-full-20261129.img
2,213,263,946 字节
MD5 8201f84ea60b9098cd0e7e70c781483e
```

`OPiCM4_ab-buildroot-20261130.img` 是误打的 6.1.141，不要烧。

重打同一份时，打包脚本会先检查 boot 里的版本字符串和根文件系统里的模块目录，不是 5.10.160 就停：

```sh
bash opi-cm4/pack-updateimg.sh ~/k11c-build/tree \
  ~/opi-kernel-build/bootpack/boot.img \
  ~/opi-ab-fw/full/system_a.img \
  ~/opi-ab-fw/full/system_b.img
```

## 烧录

分区表和 K11C 不一样的时候用 RKDevTool 的 **Upgrade Firmware** 整包烧。线接底板 **USB3-A Device** 口（公对公），按住 BOOT 再上电，工具认出 MASKROM 后选这个 `update.img`。

烧完从 A 槽起来。串口或 SSH 上应看到：

- `/etc/k11c-release` 是 `opi-cm4-br 2026-11-29 slot-a`
- `/proc/cmdline` 里有 `android_slotsufix=_a`
- `journalctl -u k11c-fakevo` 里有 `flips=60`

换槽和 K11C 相同：新根文件系统写进没在跑的那一槽，再拨 misc。步骤见仓库根目录 README 的「换槽升级」。
