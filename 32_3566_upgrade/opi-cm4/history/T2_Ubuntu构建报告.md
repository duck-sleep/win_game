# T2 官方 Ubuntu fakevo 构建报告

- 日期：2026-11-25（2026-11-28 修正插件打包、MPP 帧生命周期并完成无头码流验证）
- 试跑包：`32_3566_upgrade/opi-cm4-今晚试跑/`
- 构建方式：官方镜像根分区副本 + arm64 jammy chroot + `qemu-aarch64-static`；没有在板子上编译。
- 原始 `official.img` 全程只读，SHA256 仍为 `9f332a11952c7a0b962e5e17dd9a522ad5529e45a7a617767b81d6a7d12914d6`。

## 源码与构建

| 项目 | 来源/版本 | 构建选项 |
| --- | --- | --- |
| Rockchip MPP | BSP 源码快照 `b2d0778d4dbbd621ec5f77228fb213546e92837b`，pkg-config 版本 `1.3.9` | CMake Release，`BUILD_TEST=OFF`，安装到 `/usr` |
| gstreamer-rockchip | BSP 源码快照 `c171e4961f4c17e3645d1544252c1dd08139a8eb`，插件版本 `1.14.4` | Meson；`rockchipmpp=enabled`，RGA、X11 image sink、KMS source 关闭 |
| fakevo | 现有 `fakevo.c` | GCC `-O2 -Wall -Wextra`，链接 libdrm 与 GStreamer |

关闭 RGA/X11/KMS 插件是因为本次 fakevo 直接使用 DRM；没有为此改 fakevo 源码。2026-11-28 板端无头测试发现旧版 `gstmppenc.c` 在 `encode_put_frame` 成功后没有销毁调用侧 `MppFrame`，每帧遗留一个 DMA-BUF fd；已按 Buildroot 树中新版插件的成功/失败清理写法修正，并在失败分支使用 `mpp_frame_deinit(&mframe)`。最小补丁保存在试跑包根目录 `T2-mpp-frame-lifecycle.patch`，已对 BSP 源码快照做过 `patch --dry-run -p1` 干净应用检查。

## 离线产物

| 文件 | SHA256 | 说明 |
| --- | --- | --- |
| `opt/k11c-kvm/vo/fakevo-opi-jammy` | `bb9e7c7a349e5050154928408cdbeca941c0bb431cc0016aceaaf6850afea4a0` | aarch64 动态可执行文件 |
| `opi-jammy-mpp-gst.tgz` | `3ae2c24432f7cf61e2382788e0f001ce61c6be102bbd2456a9b106b9eb38cdc0` | MPP 库/头文件/pkg-config、Ubuntu 22.04 版 Rockchip GStreamer 插件及 H.265 parser 依赖 |
| 包内 `usr/lib/aarch64-linux-gnu/gstreamer-1.0/libgstrockchipmpp.so` | `72ee6f7964f087ddd587c4914f974fa8000c0ca3fcdb4541767eea15ea820c96` | aarch64；GStreamer 1.20.3；MPP 1.3.9；不依赖 RGA；已修 MPP 帧生命周期 |
| 包内 `usr/lib/aarch64-linux-gnu/gstreamer-1.0/libgstvideoparsersbad.so` | `1c30c066f93dc3d67462614796932c537fc16a77124d4f96cdbeb675b31ce574` | 提供 `h265parse` |
| 包内 `usr/lib/aarch64-linux-gnu/libgstcodecparsers-1.0.so.0.2003.0` | `915bace7011c74293af73cdde4bd42e2c3a530f85accae9a8a808e1be89a852b` | `libgstvideoparsersbad.so` 的 codec-parser 依赖；包内保留 `.so.0` 软链 |
| `debs/SHA256SUMS` | 见文件本身 | 98 个离线 `.deb` 的逐文件校验值 |

`.deb` 闭包是通过比较官方镜像原始 dpkg 状态与构建后状态得到的，共 98 个新增或升级包。Windows 侧已执行 `sha256sum -c SHA256SUMS`，98/98 通过。

## 已证

1. `file fakevo-opi-jammy` 显示 `ELF 64-bit LSB pie executable, ARM aarch64`。
2. chroot 与崭新官方镜像离线安装后的 `ldd` 均没有 `not found`。
3. MPP 与 gstreamer-rockchip 均完成原生 arm64 编译；`rockchip_mpp.pc` 报告版本 `1.3.9`。
4. 在官方镜像的新副本上，用 `unshare -n` 建立无网络命名空间后实际运行 `install-on-ubuntu.sh`：
   - 98 个包安装/配置完成；
   - `dpkg --audit` 输出为空；
   - 新 fakevo 已落到 `/opt/k11c-kvm/vo/fakevo-opi-jammy`，类型和依赖正常。
5. 离线安装脚本先安装 `python3-minimal`，再安装其余包。这是实测修正：`python3` 对同版本 `python3-minimal` 有 pre-dependency，单纯按文件名字典序执行 `dpkg -i debs/*.deb` 会失败。
6. 2026-11-28 板端复核发现初版 tgz 实际漏掉 `libgstrockchipmpp.so`。已在 rk-vm 的官方 Ubuntu 22.04 根分区副本中重编插件（GStreamer 1.20.3、MPP 1.3.9、`rga=disabled`），重新打包。板端 `install-on-ubuntu.sh` 返回 0 并输出 `INSTALL_OK`，`dpkg --audit` 为空。
7. 真实 RK3566 板端 `gst-inspect-1.0 mpph265enc` 注册成功；60 帧、640x480、60 fps 的 `videotestsrc ! mpph265enc` 返回 0，产出 287120 字节 H.265。K11C Buildroot 现成插件因依赖 `GLIBC_2.38` 不能用于官方 Ubuntu 2.35，本包没有复用该插件或 RGA。
8. `h265parse` 由 `libgstvideoparsersbad.so` 提供，并依赖 `libgstcodecparsers-1.0.so.0`。本包只收这两个解析器文件及软链，没有安装会拉入 82 个包的完整 `gstreamer1.0-plugins-bad`；安装脚本现在同时检查 `mpph265enc` 和 `h265parse`。
9. 修复前 1920x1080@60 无头编码在默认 1024 fd 上限下约 16 秒耗尽描述符，采样为每秒新增约 62 个 `/dmabuf:` fd。修正 MPP 帧生命周期后，40 秒采样稳定在 34–36 个 fd，连续运行 151 秒仍为 35 个，`Too many open files` 为 0。
10. 无头 fakevo 与本地 WebRTC 网关已跑通；桌面浏览器打开 `http://192.168.31.110:8000` 显示彩条和跳动数字。初次测量为 `video/H265 1920x1080 fps=59-60 dropped=0 lost=0 jb_ms=8.6`；2026-11-28 02:22 UTC 复核页面为 60 fps、丢帧 0、缓冲 8.4 ms，网关累计 `lost=2`，在 02:21:57–02:22:01 窗口内没有增长。浏览器控制台无报错，页面 `/state` 与网关 `/stats` 请求均返回 200。
11. 最终包在板子已运行 KVM 的情况下再次执行 `install-on-ubuntu.sh` 也返回 0 并输出 `INSTALL_OK`。安装脚本先移除正在运行的三个旧可执行文件再复制，避免 `cp` 报 `Text file busy`；`dpkg --audit` 为空，`mpph265enc` 与 `h265parse` 均注册成功。

复现/核对命令：

```sh
cd opi-cm4-今晚试跑/debs
sha256sum -c SHA256SUMS
sh -n ../install-on-ubuntu.sh ../run-kvm.sh ../check.sh ../k11c-gadget.sh
file ../opt/k11c-kvm/vo/fakevo-opi-jammy
sha256sum ../opi-jammy-mpp-gst.tgz
tar -tzf ../opi-jammy-mpp-gst.tgz | grep -E 'libgst(rockchipmpp|videoparsersbad)|libgstcodecparsers'
```

## E1 板端状态（2026-11-28）

已证：

- 官方 Orange Pi Ubuntu 1.0.6、内核 `5.10.160-rockchip-rk356x`。
- 修复包安装成功，`mpph265enc` 与 `h265parse` 均注册成功，真实 MPP 硬件编码成功。
- `/dev/dri/card0`、`card1`、`renderD128`、`renderD129`、`/dev/mpp_service`、`/dev/rga` 均存在。
- 无 HDMI 时 `fakevo --enc --headless --seconds 0` 稳定输出 1920x1080@60 H.265；MPP 帧生命周期修复后 fd 不再增长。
- RTP/WebRTC 与网页出图通过；桌面浏览器截图见 `opi-cm4-今晚试跑/T2-E1-stream.png`。

仍未证：

- `/sys/class/udc` 为空，extcon 处于 USB-HOST 模式；尚未验证 HID gadget 和电脑键鼠枚举。当前 USB 线接在主机口，HID 测试需要改接 USB3-A Device 口并使用 USB A-A 数据线。
- 手机同 WiFi 打开 `http://192.168.31.110:8000` 的首次连接被电脑网页挤掉；当前网关只允许一个观看端，电脑页已关闭，手机重试待确认。桌面浏览器已通过。
- HDMI 状态为 `disconnected`，但本次远程合成码流验收不依赖 HDMI，故不把电视画面列为前置条件。

QEMU chroot 没有 RK3566 的 `/proc/device-tree/compatible` 和 `/dev/mpp_service`，所以 QEMU 下 `gst-inspect-1.0 mpph265enc` 失败只能说明模拟环境无法探测硬件；真实板子已经通过同一检查。

## 证据

- `T2-verification.txt`：chroot 内 file、ldd、MPP 版本与 inspect 输出。
- `T2-offline-test.txt`：无网络新副本测试总结。
- `T2-offline-install.log`：98 个包的完整 dpkg 安装日志。
- `T2-offline-ldd.txt`：崭新镜像安装后的 fakevo 类型与依赖。
- `T2-offline-dpkg-audit.txt`：空文件，表示 dpkg audit 通过。
- `changed-packages.txt`：98 个新增/升级包的精确版本清单。
- `opi-cm4-今晚试跑/T2-plugin-rebuild.log`：Ubuntu 22.04 插件重编日志。
- `opi-cm4-今晚试跑/T2-mpp-frame-lifecycle.patch`：MPP 帧生命周期最小补丁，已通过基线源码 dry-run 应用检查。
- `opi-cm4-今晚试跑/T2-E1-board-verification.txt`：真实板子安装、注册、编码、fd 修复与当前接线状态摘要。
- `opi-cm4-今晚试跑/T2-E1-stream.png`：桌面浏览器实际收到的 H.265 彩条与跳动数字画面。
