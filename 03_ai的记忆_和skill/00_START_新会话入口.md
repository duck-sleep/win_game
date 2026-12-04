# 00_START — 新会话 1 分钟读完入口（2026-12-04 中午更新）

> **2026-12-04 香橙派 CM4 ✅ 已收口**：WiFi 固件路径已修（平铺 `/usr/lib/firmware/fw_bcm43456c5_ag.bin`+`nvram_ap6256.txt`，build.sh 原来按 .config 的 cyw43455 路径装所以 error -2）。修复后构建已用 `k11c-ab-update.py` 走 B→A→B **双向换槽上板验证全过**：WiFi 自动连、USB 键鼠（1d6b:0104）、:8000 网页 200、公网 cloud 转发中、ab-mark 两槽都 successful（misc 偏移 2048 魔数 `\0AB0`）。已提交 `453ca5c`。可用整包：`D:\02_baidu\自建镜像\OPiCM4_buildroot-jetkvm-ab-20261204-fix-wifi.img`（sha256 `589b3b26…`，**这是好的**，之前记忆里 1e221d1c 那份是坏构建已废弃）。注意：dmesg 里 `/config.txt`、`/clm_*.blob` 的 error -2 无害。未验证：HDMI 真机出画面、蓝牙。欠：干净目录（新 clone）编译验证在 VM 后台跑。板子跑 B 槽，IP 192.168.31.112（SSH 密钥已装 id_ed25519，root 密码 123）。
>
> **2026-11-08 小鸡 T4n**：启明星 NS。蓝牙 HD 已通，小星星用户确认没问题。黄色窗口：`27_small_chicken_controller\启动.bat`（`hapticx_gs\`，点缀色 `#f5c518`，蓝牙 49 字节 / 40 ms，界面里有「唱小星星」）。灯还在跑马时先 `停闪并连上.bat`。账在 `gamesir-t4n-rumble-line.md`。
>
> **2026-11-06 开新线**：盖世小鸡 **GameSir T4n**（FCC `2AF9S-T4N` / CMIIT `2024DP6412`，用户说没有接收器），工程目录 `27_small_chicken_controller`，目标同样是"唱小星星"。
> 本机实测：USB 插上就是 **Xbox 360 兼容身份 `045E:028E`**（HID 集合 `IG_00`，usage 4 Gamepad，序列号 `3286963A` 稳定，驱动是微软 `xusb22.inf`/XnaComposite，三节点全 OK），hidapi 能打开；一次到位、没有反复枚举（"老枚举"的机制是**换 USB 口=新设备**+首次装驱动时联网找驱动失败反复重试）。
> 11-06 把「没有接收器」推断成摆锤款，**11-08 已作废**，以上面那条为准。

> **2026-11-04 开新线**：机械师 G6 V2 三模手柄，NS 模式 USB 直连，本机认成任天堂 Pro 手柄 `057E:2009`。目标是让它的 HD 振动唱小星星，再接上 25 的编码器做音频转振动。工单在 `12_win_上机跑\16_机械师唱小星星.md`（N0–N9），工程目录 `24_machine_teacher_control`。本机握手（`80 02/03/02/04` 加开振动子命令 `48 01`）已通，探针 `tools\probe_ns_usb.py`。**下一步 N1：用户手感确认 160/320/640 Hz 是否真不同。** 不同才往下做；三段一样就说明这只手柄不认 HD 频率，停。
>
> **2026-11-05 复核（同一条线）**：N1 已过（160/320/640 分得出，强弱也分得出 ⇒ 频率真生效），N2/N5/N6 对拍 11 个测试全过，`hapticx_ns/` 照抄 25 版式做完（蓝底、出口换 NS `0x10`），**小星星唱通了**（用户原话"唱的很好听"）。剩下的都不是代码问题：① 🔴 低频内容把高频振荡器夹到 81.75 Hz（54/300 块，最大偏 759 音分）三选一待拍板；② 单侧不震（只发左或只发右感觉不到，`SWAP_LR` 仍 False），用 `tools\rumble_test.py --lr-matrix` 定位；③ 瞬态/包络参数仍是设计未校准。账在记忆 `machenike-g6v2-hd-rumble-line.md`。

> **2026-10-13**：`25_xbox_control` 的 Windows 雷云对照已收口。编码器出口（纯音、敲击、扫频、左右不同）和 DLL 逐帧相同。整首歌和 USB 没对过。下一件事用户还没指定。重开这个项目读 `04_workbuddy_记忆与skill\skills\hapticx-dll-align\SKILL.md`。下面的掌机快照仍是 2026-09-12，没有在 10 月复核。

> **2026-10-19 更新**：假源软路径 T0–T9 已收口（功能过、延迟不过：电视落后手机 ≈13.2 s）。
> 文档 §2.2/§2.3 已画软路径 vs MPP 硬路径框架（含 VPU/RGA/GPU/NPU），细案已拆成 **T10–T17（§9.2）**。
>
> **2026-10-19 深夜更新**：用户拍板 **codec 用 H.265**、"你看着做" ⇒ 第二轮已开工。
> **T11 素材过**；**T12 `fakevo` 电视直出机器侧全过**（60 帧 / miss=0 / CPU 4.3%，对照软路径 320% + 13 s 缓冲）。
> 接手先注意两件事：① **板子现在是"停了 lightdm"的状态**，电视画面由 `systemd-run` 单元 `k11c-fakevo` 常驻直出，
> 不是故障；要回桌面 `sudo systemctl start lightdm`。② 还欠两条人确认：**T12 第 4 条（人看电视）** 和
> **T10（手机开 `http://192.168.31.89:8002/probe.html` 看 `webrtc H265` 是否 true）** —— T10 不过就要回头改 H.264。
> 下一步是 T13（同一块缓冲送 `mpph265enc`）。日志 `日志\2026-10-18.md`、`2026-10-19.md`。
>
> **2026-10-18 更新**：`14_K11C做JetKVM式IP-KVM_方案.md` 已整份重写成"上半给人看 / 下半给 AI 看 + T0–T9 任务清单"。
>
> **2026-11-09**：K11C 已烧成 Buildroot，工单 `12_win_上机跑\17_3566支持buildroot.md`。板子是 `k11c-br 2026-11-09 build2`，`192.168.31.90`，`ssh root@kickpi.local`。网络升级已验过。JetKVM 还没搬（从 K1 继续）。回退包仍是 `K11C_v12_ubuntu2404_selfbuild-kvm-mousefix-20261026.img`。
> - 材料够，不用再下百度：VM SDK + VM 联网下缺的包。
> - 只做 V1.2。新分区表把 userdata 扩到 2G，给网络升级用。
> - 用 systemd，JetKVM 服务原样搬；`fakevo` 要用 Buildroot 工具链重编。
> - WiFi 芯片是 SWT6621S，SDK 的 rkwifibt 能处理。
> - 板上禁止敲不带参数的 `update`：那是恢复出厂。
> - 板子现在仍是 Ubuntu。
>
> **2026-10-17 开了第二条线：KICKPI K11C（RK3566）做 JetKVM 式 IP-KVM。**
> - 给人看的方案（**两层结构**：上半部分给人读、下半部分给 AI 读）：`12_win_上机跑\14_K11C做JetKVM式IP-KVM_方案.md`
>   （实测记录在它的 **§5.4**，照搬 JetKVM 的移植清单在 **§2-Q18**）
> - 编译/烧录链：`12_win_上机跑\13_KICKPI_K11C_RK3566_编译烧录.md`
> - 日志：`04_workbuddy_记忆与skill\日志\2026-10-15.md`、`2026-10-17.md`
> - 新 skill：**`usb-gadget-hid-bringup`**（板子点亮成 USB 键鼠 + 主机不认的排查顺序）
> - 进度：**内核开 HID gadget + Type-C 写死 `dr_mode=peripheral` 已烧板实测通过** ——
>   Windows 认出 `MI_00 键盘 / MI_01 绝对鼠标 / MI_02 COM15`，打字用剪贴板回读验证成功，
>   绝对鼠标把光标移到屏幕正中。已把 gadget 脚本烘进 rootfs 做开机自启（并 mask 掉官方 adb gadget）。
>   **未了**：重刷后主机一度不枚举，卡在物理连接/主机侧，见日志第五节。
> - 编译机：`rk-vm`（`rk@192.168.234.141`，SDK 在 `~/k11c`）；⚠️ **别和安卓编译 VM 同开**。

> 冲突时以本文件【当前状态】为准。更多细节见 02_知识库_整理版.md 、04_workbuddy_记忆与skill\MEMORY.md。
>
> **记忆存放（用户 09-12 明确，所有 AI 共用）**：会话记忆、长期事实、每日日志、skill **一律写到** `D:\win_game_project\03_ai的记忆_和skill`。技术文档写到 `D:\win_game_project\12_win_上机跑`。

## 项目一句话
SNM970/OK700 掌机（QCS8550 kalama Android 15 BSP）定制；主战场是「安卓雷云 / HapticX」：系统音频→FFT贝司分析→手柄震动。

## 当前状态快照（2026-09-12 深夜）
| 线路 | 状态 | 说明 |
|------|------|------|
| HapticX Windows 官方路径 | ✅ 2026-10-13 收口 | 按 DLL 抄。左右分声道已对齐。详见 `01_记忆原档\projects\25_xbox_control\project_memory.md`。整首歌 / USB 未对 |
| HapticX Android 现役 | ✅ **0.1.17** | 板上真采 + 四档 + 悬浮马达条。DSP 已改回 Windows `analyzer.py`（只看 30–130Hz）。用户确认「好像还行」 |
| 采集-FF 驱动 | ✅ | xone + `eventN` + `ff_bridge` 实震。**板载 hv-haptics 也有 FF_RUMBLE，别发错** |
| 预装进大包 | ✅ 源已换 **0.1.17** | QSSI `vendor/meig/HapticX/HapticX.apk` = 0.1.17（`.0.1.12.bak` / `.0.1.0.bak`）。`qssi.mk` 已 inherit |
| P2 A2DP/ff 开机 | ✅ 源已齐 | `kalama.mk` offload=true + 两份策略 XML + `hapticx_ff/`（开机桥 + appops）。**尚未 inc 出包** |
| Git 仓 | ⚠️ | 工作区 App 源码仍是 **0.1.0**；0.1.17 只在板子 / VM 预装 APK / 本地工程，**没 commit** |
| OTG / 充电栈 | ⏳ | 带电 Hub 复测未关 |
| SSD | ✅ | `7FEE-F970`：GAMES + PS2/bios |
| AetherSX2 | ✅ 已重装 | 09-12 晚发现丢了，已装回 v1.5-3668 并打开向导 |

## 对 Windows 雷云的差距
| 环节 | 状态 | 说明 |
|------|------|------|
| DSP 菜谱 | ✅ | 0.1.17 与 analyzer.py 对齐；0.1.15/16 用 PCM 顶满是弯路，已撤 |
| 出声（蓝牙） | 🟡 | 板上已 push；源已进 VM，等 inc 进包后重刷不再丢 |
| 马达能震 / 静音能停 | ✅ 0.1.17 | 动态档现场过；悬浮条可在游戏上看到强弱 |
| 偷听系统/游戏声 | ✅ | AudioPlaybackCapture。REMOTE_SUBMIX 本板 peak 常 0，勿当成功 |
| 四档 UI | ✅ | 受控/均衡/动态/自订 + 三柱增益 |
| LRA / 扳机 | ❌ | 两端都没有 |
| SPEAKER / 3.5mm | ❌ | HAL 仍死，出声认 A2DP |

## 今天待办
- 用户自己编大包（不必删 Image）：`./SNM970_A15_build.sh userdebug kalama 01 inc`
- 刷完验：`versionName=0.1.17` 在 `/system/priv-app/HapticX`；`getprop persist.bluetooth.a2dp_offload.disabled` = true；`pidof ff_bridge`
- 刷完仍要点一次「开始捕获」（MediaProjection 系统弹窗没法预装掉）
- 验收清单：`12_win_上机跑\11_安卓雷云技术.md` 第 5 节（`14` 已改成指向 11）
- ⚠️ 发震动前重拿节点：`grep -E 'Microsoft Xbox' -A6 /proc/bus/input/devices`

## 环境速查
VM: ssh laide@192.168.64.130  
代码: `/home/laide/Desktop/10_code/{LA.VENDOR.15.4.3, LA.QSSI.15.0}`  
产物: `vendor/vendorcode/build/SNM970_userdebug_01.zip`  
ADB: `C:\platform-tools\adb.exe`  
WiFi adb: 上次 `192.168.31.228:5555`（重启会变）  
App: 板上 **0.1.17**（priv-app stub 仍 0.1.0，数据区覆盖）。下次 inc 预装就是 0.1.17。签名必须 VM `platform.pk8`  
音箱: SRS-XB10 `B8:D5:0B:3E:EB:CC`  
手柄: Razer 1532:0a3f，近期 event5  
SSD: `/mnt/media_rw/7FEE-F970`（文件管理器里叫「安卓」盘）

## 工作约定
- 中文；VM / 6h 编译 / 刷机 **用户自己动手**
- 绝不 `git add -A`；改内核先 `rm -f device/qcom/kalama-kernel/Image`
- 记忆写 `03_ai的记忆_和skill`，技术写 `12_win_上机跑`

## 新会话阅读
- 状态 → 本文件
- 安卓雷云 → `12_win_上机跑\11_安卓雷云技术.md`（第 1–2 节：Linux 对照 + 安卓术语；第 5 节验收；历史在文末附录）
- Windows 雷云 → `10_动态触觉反馈技术.md`
- PS2 / 传 ROM → 本文件「掌机资源」+ skill `push-to-snm970-storage`

## 掌机资源（09-12 复核）
| 资源 | 路径 |
|------|------|
| PS2 模拟器 | AetherSX2 `xyz.aethersx2.android` v1.5-3668。APK：`E:\@【已整理】经典游戏rom\roms\ps2\AetherSX2-v1.5-3668.apk` |
| PS2 BIOS | 内部 `/sdcard/PS2/bios/`（09-12 从 SSD 补回）；SSD 备份 `/mnt/media_rw/7FEE-F970/PS2/bios/`。推荐 scph39001.bin |
| 游戏 | SSD `GAMES\`：战神2 `.chd`、寄生前夜 `.iso`、game.iso、jade-garden-serenade.mp3 |
| PSP 模拟器 | 系统预装 PPSSPP |
| 前端 | OnionKnight（`app.gamenative`）。**新 sideload 的应用不会出现在这页**，要用 `am start` 或系统桌面 |

## 永久有效坑（Top）
1. 改内核/DT/.ko 先删 `device/qcom/kalama-kernel/Image`
2. WiFi adb 先 `tcpip` 再 connect 板子 IP
3. `appops set com.meig.hapticx PROJECT_MEDIA allow`
4. 自播自采禁止主线程 AudioTrack 写 SPEAKER
5. `pkill -f ff_bridge` 会杀到自己；勿在桥活着时 `logcat -c`
6. USB 传文件写 `peripheral` 不是 `device`；完事切回 `host`
7. 禁止 `git add -A`；刷机前 debugfs 验包
8. 重刷丢 A2DP 策略：push apc_btq/ha_btq + `a2dp_offload.disabled=true` + 杀 audioserver + 开关蓝牙
9. 均衡档对薄低音可能不震，先切 **动态**
10. 桌面是 OnionKnight 时，新装 App 图标看不见 ≠ 没装上
11. 安卓采集瘦时**不要**用整段 PCM 顶马达（0.1.15/16 条会跑满）。只放大 30–130Hz（`CAPTURE_SCALE`），映射跟 Windows 走
12. `hapticx_ff.rc` 用了 `seclabel u:r:su:s0`，只适合 **userdebug**，user 包桥起不来
