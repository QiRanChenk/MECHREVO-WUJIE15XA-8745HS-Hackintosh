# MECHREVO WUJIE15XA (Ryzen 7 8745HS) — macOS Tahoe OpenCore EFI

机械革命 无界15XA（R7 8745HS / Radeon 780M）安装 macOS 26 Tahoe 的 OpenCore 1.0.8 EFI。
English summary at the bottom.

> 仅供学习研究。黑苹果不受 Apple 支持，使用风险自负。请勿用于商业用途（GPU 驱动部分为非商业许可）。

## 硬件

| 部件 | 型号 | 状态 |
|---|---|---|
| CPU | AMD Ryzen 7 8745HS (Zen 4, Phoenix) | ✅ 原生内核 + AMDRyzenCPUPowerManagement |
| 核显 | Radeon 780M | ✅ Metal 加速（nullarc，需单独安装）；内屏 120 Hz，HiDPI 1280x800 / 1440x900 / 1920x1200 和原生 2560x1600 可切换（需修改版 nullarc，见下文） |
| Wi-Fi / 蓝牙 | MediaTek MT7922 | ✅ AirportMtkWlan（含本仓库竞态修复）+ SimpleMtkBt |
| 有线网卡 | Motorcomm YT6801 | ✅ [yt6801-for-macOS](https://github.com/MiniYv/yt6801-for-macOS) DEXT（系统内安装，需 `dk=0x8001`） |
| 声卡 | Conexant SN6140 | ✅ AppleALC `alcid=21` + SimpleHDA（扬声器、内置麦克风） |
| 触摸板 | I2C HID | ✅ VoodooI2C（多指手势、轻点） |
| 键盘 / 亮度键 | PS/2 | ✅ VoodooPS2 + BrightnessKeys（`SSDT-EC-USBX` 中 `_Q14/_Q15` 转发） |
| 电池 / 电源适配器 | — | ✅ `SSDT-BAT-WUJIE`、`SSDT-AC0-WUJIE` |
| NVMe | 两块第三方 SSD | ✅ NVMeFix + PCIe ASPM L1 |
| 摄像头 | UVC | ✅ QuickTime / 腾讯会议可用（第三方应用需用 `tools/tcc/tcc-grant.sh` 授权）；Photo Booth 有画面但上下颠倒 |
| 外接显示器 | HDMI / USB-C | ✅ 扩展桌面、热插拔、合盖外接；两口可同时用（`phxfb3=1`）。需修改版 nullarc + `tools/hdmi`，最高 340 MHz 像素时钟（4K60 不行），见下文 |
| 睡眠 | — | ✅ 休眠（S4）：点睡眠/合盖后写镜像断电，按电源键恢复到原桌面（需要本仓库的 WujieSleepPolicy + 修改版 nullarc，见下文）。固件无 S3 |

空闲功耗：SoC 封装约 7 W，整机熄屏约 14.5 W（GPU 限频 + 时钟门控后）；看视频约 20–30 W。

## 目录

```
EFI/                 OpenCore 1.0.8 EFI（BOOT + OC）
ACPI-src/            本机 SSDT 源码（.dsl）
patches/             对上游驱动的修改（GPL/BSD 要求公开）
src/WujieXhciIntx/   AMD xHCI 改用 INTx 中断的 kext 源码（免轮询，睡眠唤醒后自动恢复）
src/WujieSleepPolicy/ 睡眠策略 kext 源码：一律休眠、绝不进 S3，并把休眠密钥写入 NVRAM
tools/phxwake/       唤醒后重新初始化核显并恢复显示的常驻服务
tools/tcc/           关闭 AMFI 后给第三方应用授权摄像头/麦克风的脚本
tools/gpuclk/        开机给 780M 限频到 800 MHz（省约 25 W），并调用 gpucg
tools/gpucg/         打开 780M 时钟门控（MGCG/CGCG/CGLS，省约 2 W）
tools/powerbar/      菜单栏面板：充放电功耗、SoC 功耗、温度、预计续航；电量记录（曲线、自选时间区间、每次充放电的时长和平均功率，按历史用量估计续航）；CPU 模式和核显频率上限；外接屏亮度/音量；记住内屏亮度；代替系统询问摄像头/麦克风权限（关闭 AMFI 后系统不弹窗）；内屏 60/120 Hz 切换，显示实测刷新率，切换后有自动消失的提示，看不清画面时按 Control-Option-Command-1 回到 120 Hz（需要 nullarc fork 的 `wujie-panel-60-120` 分支，用 `WJ_RATES=1` 编译 PhxAccel；驱动没有这项功能时不显示）
tools/cppc/          CPU 调频服务：开机启用 AMD CPPC，按 powerbar 里选的模式设置能效偏好（需 nullarc PR #21 的 PhxCPPC.kext）
tools/ryzenstat/     读 MSR / 每核功耗的小工具（需本仓库补丁版 CPU kext）
tools/hdmi/          HDMI 外接显示器：点亮 HDMI 口、热插拔、按 EDID 选分辨率、DDC/CI 调显示器亮度（见下文"外接显示器"）
tools/phxboot/       系统更新后自动恢复 nullarc 的 Metal 插件（见下文"系统更新"）
```

## 需要自行下载的文件

以下组件许可证不允许或未声明允许再分发，**仓库里没有**，config.plist 中已保留条目，请下载后放进 `EFI/OC/Kexts/`：

| 文件 | 来源 |
|---|---|
| `PhxBringup.kext` | [luuumi-dev/nullarc](https://github.com/luuumi-dev/nullarc) release（0.4.0）中的 `EFI/OC/Kexts/`，系统内另需按其 INSTALL 安装 PhxAccel 等 |
| `AMFIPass.kext` | [dhinakg/AMFIPass](https://github.com/dhinakg/AMFIPass)（1.4.1） |
| `SimpleHDA.kext` | [laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA)（1.0.0） |

## SMBIOS

`PlatformInfo > Generic` 中序列号、MLB、UUID、ROM 已清空。请用 [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) / `macserial` 为 `MacBookPro16,1` 生成自己的，ROM 填本机网卡 MAC。

## 安装要点

1. 安装阶段在 boot-args 加 `-phxbringupoff`，并去掉 `amfi=0x80 amfi_get_out_of_my_way=0x1 -amfipassbeta`（安装器内无 GPU 加速）。
2. 进系统后按 nullarc INSTALL 安装 GPU 部分，再恢复上述 boot-args。
3. EFI 可放在 Windows 的 ESP 上，用 `bcdedit` 或 BIOS 添加 `\EFI\OC\OpenCore.efi` 启动项。
4. 安装 [yt6801-for-macOS](https://github.com/MiniYv/yt6801-for-macOS) 并在系统设置里允许驱动扩展。
5. 睡眠：按下文“睡眠（休眠）”一节配置；不配置的话请 `sudo pmset -a disablesleep 1`（无 S3，直接睡眠后无法唤醒）。
6. 系统更新前先备份 EFI，并先打好下文"系统更新"里的补丁。
7. OpenCore 菜单里多出一个 `NO NAME`（选它会回到菜单）：那是 OpenCore 自己所在的 ESP。`EFI/OC/.contentVisibility`（内容 `Disabled`）把它藏起来。本机键盘在菜单里按 Ctrl+Enter 设默认项不生效，可以在 macOS 里改 OpenCore 转存的启动顺序 `4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:OCBtOrder`，把 macOS 的 Boot#### 排到第一。

## 系统更新

26.7.2 → 26.7.3（OTA，`softwareupdate`）实测：OpenCore 里的 kext、辅助内核集合（PhxAccel、VoodooHDA）都不用动。唯一的问题是 nullarc 的 Metal 插件：`install.sh` 把它装在 `/System/Library/CoreServices/CoreTypes.bundle/Contents/Library/PhxGPU`（这个目录是指向数据卷的 firmlink），系统更新会重建这个目录，PhxGPU 被删掉。结果是 Metal 设备数为 0，WindowServer 在 CoreDisplay 里断言 `Failed to create MetalDevice` 连崩 3 次，phxboot 的保护机制把桌面退回固件帧缓冲（只剩一个分辨率、没有加速）。

`tools/phxboot/phxboot-autorestore.patch`（基于 nullarc 0.4.0 的 `phxboot.sh`）在每次开机、WindowServer 取 Metal 设备之前，发现 PhxGPU 缺失就从 `/Users/Shared/gpu/backup/PhxGPU.tgz` 解回。每次正常开机结束时，如果插件或 `nvrm610.conf` 变过，就重新打包这份副本（不含 shader 缓存）。实测：模拟删除后重启，自动恢复，WindowServer 没有崩溃。

```
sudo patch /Users/Shared/gpu/phxboot.sh tools/phxboot/phxboot-autorestore.patch
```

打补丁后下次正常开机会自动生成 `PhxGPU.tgz`。已经掉回固件帧缓冲的话，运行 `sudo tools/phxboot/phxgpu-restore.sh` 再重启。重装 nullarc 会覆盖 `phxboot.sh`，需要重新打补丁。

### boot-args 说明

| 参数 | 作用 |
|---|---|
| `amfi=0x80 amfi_get_out_of_my_way=0x1 -amfipassbeta` | nullarc GPU 用户态组件需要 |
| `phxdebug=1` | nullarc 调试接口（gpuclk 用到） |
| `alcid=21` | SN6140 声卡布局 |
| `ryzenidle=1` | 本仓库补丁版 AMDRyzenCPUPowerManagement：空闲用 `hlt`（0=上游，2=CC6，CC6 会导致画面不刷新且更耗电） |
| `dk=0x8001` | 允许 YT6801 DEXT 绑定被 ACPI 标记为 built-in 的网卡 |
| `phxkick=0 wujiexhci=1` | 关闭 PhxXhciKick 轮询，改由 WujieXhciIntx 把 AMD xHCI 切到 INTx（加载 45 秒后切换，之前自带 2 ms 轮询；`wujiexhci=N` 指定秒数）。回退：删掉 `wujiexhci=1` 并设 `phxkick=2000` |
| `keepsyms=1` | panic 报告带符号。不要日常加 `debug=0x100`：panic 后会停在黑屏上全核空转，一小时耗掉大半电池 |

## 睡眠（休眠）

这台机器的固件没有可用的 S3（DSDT 里 `_S3` 被改名成 `XS3`，强行进 S3 无法唤醒），能用的是休眠：写内存镜像、断电，按电源键后恢复到原来的桌面。实测从内核恢复到桌面画面出现约 2 秒。

| 组成 | 作用 |
|---|---|
| ACPI 补丁 `XS3_` → `_S3_`（config.plist 已含） | 没有 `_S3` 时 macOS 直接拒绝睡眠（`System sleep prevented by kPMPCIUnsupported`）。S3 本身不会被使用 |
| `WujieSleepPolicy.kext`（紧跟 Lilu 注入） | 抢在 X86PlatformPlugin 之前注册睡眠策略：休眠模式开着就“休眠”，否则取消睡眠，绝不选 S3；并在自己下电时把休眠密钥 `IOHibernateRTCVariables` 抄进 NVRAM（PC 没有 Mac 的 RTC 存储，否则 boot.efi 报 `EB|H:FAIL` 后复位） |
| OpenCore `HibernateMode=Auto`、`HibernateSkipsPicker=true` | 把密钥交给 boot.efi，唤醒时不停在启动菜单 |
| `sudo pmset -a hibernatemode 25 standby 0 autopoweroff 0 powernap 0 disablesleep 0` | 立即休眠 |
| 修改版 nullarc（[QiRanChenk/nullarc](https://github.com/QiRanChenk/nullarc) `hibernate-resume` 分支的 PhxBringup + PhxAccel） | 睡眠期间挂起 GPU 提交、唤醒后重绑 VMID、放开 IOFramebuffer 的闸门、重新启用加速器 |
| `WujieSleepPolicy.kext` 唤醒后重跑 `EC0._REG(3,1)` | 休眠时 EC 断过电，回到非 ACPI 模式，不再上报事件：唤醒后合盖没反应、亮度键失效（音量键正常）。固件只在 `_WAK(4)` 里补写 `XSEC = OSEC`，macOS 这条路径走不到 |
| `tools/phxwake`（`sudo ./install.sh`） | 每次唤醒后重跑 GPU 初始化（约 3 秒）并触发上面两步 |

注意：唤醒需要按电源键；不要带 `-v` / `debug=0x100` 测试休眠（入睡时会卡死）；一次失败的睡眠可能让 MT7922 无线网卡失灵，需彻底断电（关机、拔电源、长按电源键 20 秒）才能恢复。

## 内屏 HiDPI 与缩放档

nullarc 0.4.0 给内屏只报一个 2560x1600 模式，系统里没有 HiDPI。[QiRanChenk/nullarc](https://github.com/QiRanChenk/nullarc) 的 `scaled-modes` 分支（基于 `hdmi-fb2`）改的是 PhxAccel：

- 原生模式带 HiDPI 标志，系统给出 1280x800 HiDPI。boot-arg `-phxhidpioff` 关掉。
- 另报 2880x1800、3840x2400 两个模式，系统据此给出 1440x900、1920x1200 HiDPI。选中后 WindowServer 渲染到更大的帧缓冲，放在显存保留区 0x10000000 处（本机 BIOS 的 UMA 帧缓冲为 512 MB），再由显示引擎的 DSCL 缩到面板的 2560x1600。不需要 DML，按固件给内屏管线用的方式（TTU 关闭）只改 viewport、pitch、地址和缩放参数即可。boot-arg `-phxscaleoff` 关掉。
- 唤醒和休眠恢复时，固件会把面板换回原生扫描，驱动在背光打开前把缩放器设回去；休眠后保留区内容丢失，先清成黑色。

坑：HUBP 的 pitch 必须是 64 像素的倍数，3360x2100（1680x1050 HiDPI）宽度不满足，会斜着错位，所以去掉了（Linux 对这个宽度用的 pitch 是 3392）。帧缓冲必须在 CPU 能访问的范围内，因为 PhxAccel 每帧用 CPU 把 WindowServer 的画面拷到扫描缓冲。

## 外接显示器（HDMI 口 / USB-C 口）

nullarc 0.4.0 只驱动内屏。这里让机身 HDMI 口和 USB-C 口（DP 交替模式，例如 USB-C 转 HDMI 转接器）成为 macOS 里真正的第二块屏（扩展桌面、热插拔、显示器休眠、合盖外接）。再加 boot-arg `phxfb3=1` 时两个口可以各接一台、同时点亮（HDMI 用显示管线 1，USB-C 用管线 2，各有自己的帧缓冲）；不加时两个口共用管线 1，同一时间只能点亮其中一个。

组成：

1. **PhxAccel 第二个帧缓冲**：[QiRanChenk/nullarc](https://github.com/QiRanChenk/nullarc) 的 `hdmi-fb2` 分支，boot-arg `phxfb2=1`（config.plist 已含；没有这版 PhxAccel 时该参数无效果）。内核扩展不写任何显示寄存器，只提供帧缓冲、EDID、连接事件和 VBL 定时器。
2. **`tools/hdmi`**（root 服务 `hdmid`）：每 2 秒看一次 HDMI 热插拔线；插入时用 GPIO 位操作读 EDID（`ddcbb`），按首选时序生成寄存器序列（`hdmimode.py`），通过 PSP 载入 Linux 的 DMUB 固件并重启 DMCUB（`dmubboot`），点亮显示管线 1（`hdmi-on.sh`），再把模式和 EDID 告诉帧缓冲（`fb1cfg`）。拔出、显示器休眠时关闭输出。
3. **powerbar**：菜单里多一条"外接显示器亮度"（DDC/CI，VCP 0x10）。

限制：8 位色 RGB，像素时钟不超过 340 MHz（2560x1440@75、3440x1440@60 可用，4K60 不行）；只在本机的 DCN 3.1.4 上验证过两台显示器。想指定分辨率：把一行如 `2560x1440@60` 写进 `/Users/Shared/gpu/hdmi/mode` 后重插。

HDMI 声音：`hdmimode.py` 按 EDID 写好 HDMI 口的音频端点（显示器的音频能力和名称，和 Linux 写的一致），核显的 HD-audio 设备（1002:1640）由 [VoodooHDA](https://github.com/CloverHackyColor/VoodooHDA) 3.6.8 驱动：把它的 Info.plist 改成只匹配 `IOPCIMatch = 0x16401002`（这样不碰内置声卡），放进 `/Library/Extensions` 并重建辅助内核集合。不要用引导器注入版（VoodooHDA_BL）：它自带一份 IOAudioFamily，会让 SimpleHDA 带的内置声卡失效。HDMI 是数字输出，系统音量键不起作用，powerbar 里有"外接显示器音量"（DDC/CI，VCP 0x62）。

两块 2.5K 屏在 800 MHz 的核显限频下会卡，`cppcd` 在外接屏点亮时把上限提到 1600 MHz，拔掉后回到 800；也可以在 powerbar 的"核显频率上限"里手动选 800～2600 MHz。

安装：把 linux-firmware 的 `amdgpu/dcn_3_1_4_dmcub.bin` 和本机的 `vbios.bin`（Linux 下 `/sys/kernel/debug/dri/0/amdgpu_vbios`）放进 `tools/hdmi/`，然后 `sudo tools/hdmi/install.sh`。需要 boot-arg `phxdebug=1` 和带"不回读写寄存器"的 PhxBringup（同一 fork 的 `test14` 分支起）。

USB-C 口（DisplayPort）：Type-C 侧由 EC/PD 固件自己进入 DP 交替模式，显卡只看到热插拔（0x53e4）和 AUX。`dmubboot` 自己做 AUX（DP_AUX2 软件引擎：DPCD、I2C-over-AUX 读 EDID、DDC/CI）和 DP 1.2 链路训练（`dptrain`：TPS1 时钟恢复、TPS3/TPS2 均衡、按 sink 的请求调驱动、失败降速）；PHY 仍由 DMUB 固件通过 DIG1_TRANSMITTER_CONTROL（UNIPHY_C）编程。像素时钟走 DP DTO，不用 SET_PIXEL_CLOCK。像素时钟上限由训练出的链路决定（2 通道 HBR2 约 349 MHz）。实测 2 通道 HBR2 一次训练通过（VS0/PE0），调整和降速路径没有实测过。

几个值得记下的坑：

- macOS 下运行的是固件（GOP）自带的 DMUB，它不会点亮 HDMI；必须换成 Linux 的 DAL 固件，PHY/PLL 只能由它通过 3 条 VBIOS 类命令编程。
- 启用前要先像 Linux 初始化那样把发射器和 PLL 关一次，否则固件走另一条分支，显示器锁不住。
- 链路使能后要重写一次 `DENTIST_DISPCLK_CNTL`（DIO FIFO 重同步）。
- PhxBringup 的调试写寄存器会回读，回读会打乱自增数据寄存器（信息帧 RAM、I2C 数据），导致 AVI 信息帧损坏、个别显示器黑屏。
- DCN 的硬件 I2C 引擎在 macOS 下会让机器复位，DDC 改用 GPIO 位操作。
- 非采集分辨率不需要移植 DML：按固件给内屏管线用的方式（TTU 关闭、DLG 参数清零）即可。

合盖相关（都在上面的 PhxAccel 分支、`WujieSleepPolicy` 和 powerbar 里）：接着外接屏合盖时内屏下线、开盖恢复并找回亮度；合盖时关闭键盘灯（EC RAM 0x078c 的高 3 位是档位，经 WMI 的 RKBC/WKBC 读写），开盖恢复。

## 本仓库的修改

- **AirportMtkWlan**（上游 [Arxusion/AirportMtkWlan](https://github.com/Arxusion/AirportMtkWlan) `fe9db22`，GPL-3.0）：`mwx_dma_tx_cleanup` 中断与固件下载并发重入导致 double free / 开机卡死，加 `OSCompareAndSwap` 重入保护和下标检查。见 `patches/airportmtkwlan-txcleanup-fix-v2.patch`。构建：`AIRPORT_OS=tahoe ./build-macos.sh Release AirportMtkWlan`。
- **AMDRyzenCPUPowerManagement**（上游 [trulyspinach/SMCAMDProcessor](https://github.com/trulyspinach/SMCAMDProcessor) `029ef3a`，BSD-3）：空闲方式可选（boot-arg `ryzenidle`、运行时 `sysctl debug.ryzenidle`），读取 MSR `C001_0073` 得到 C-state IO 端口。另加 `debug.ryzenidle_port`、特权 user client 选择子 40–45（MSR 读写、xHCI 配置空间/MMIO 读写，调试用）。实测核心空闲合计仅约 0.14 W，CPU 侧已无可省。见 `patches/smcamd-idle-mode.patch`。构建：`xcodebuild -target AMDRyzenCPUPowerManagement -configuration Release MACOSX_DEPLOYMENT_TARGET=12.0 ARCHS=x86_64`。
- **SSDT**：电池（16 位 EC 字段拆字节）、AC 适配器（`_PSR` 绕过 ALIB）、EC/USBX + 亮度键。
- **WujieXhciIntx**（原创，MIT）：AppleUSBXHCI 把非等时传输事件放在 interrupter 1，而 AMD 15b9/15ba/15c0/15c1 只有 1 个 MSI 向量且只由 interrupter 0 触发，所以鼠标键盘事件没有中断（PhxXhciKick 用轮询绕过，2 ms 轮询约多耗 0.4 W，8 ms 鼠标发涩）。本 kext 关掉 MSI、启用 INTx，在控制器 work loop 上挂自己的 filter 中断源，清 `USBSTS.EINT`/`IMAN.IP` 后触发 Apple 的中断源；带中断风暴保护（自动退回 MSI）。运行时开关 `sysctl debug.wujiexhci`，计数 `debug.wujiexhci_irqs/_spurious/_storms`。构建：`src/WujieXhciIntx/build.sh <MacKernelSDK>`。
- **GPU 空闲**：nullarc 没设置 `CP_MEC_DOORBELL_RANGE`，默认范围盖住了图形队列的门铃，第一次敲门铃后 CP 永远报告忙（`GRBM_STATUS 0xa800302c`）。修改版 mesboot 在建队列前写入 Linux 的值（0 / 0x450）。上游 PR #14 有同样的修复。
- **权限弹窗**：为 nullarc 关闭 AMFI 后，tccd 对第三方应用不弹授权窗（日志 `Policy disallows prompt`），用 `tools/tcc/tcc-grant.sh /Applications/XXX.app` 直接写入摄像头/麦克风授权。
- **核显空闲功耗（6.5 W → 约 5 W，Linux 为 4.4 W）**：两处，都在 [QiRanChenk/nullarc](https://github.com/QiRanChenk/nullarc)。
  1. `sdma-unhalt` 分支（上游 PR #24）：nullarc 让 SDMA 引擎一直停机，RLC 等不到它的确认，核显时钟永远不门控。`mesboot` 里解除停机后空闲 6.5 W → 5.8 W。
  2. `gfxoff` 分支的 PhxBringup + boot-arg `phxgfxoff=1`（config.plist 已含）：空闲时让 PMFW 把核显整块断电（GFXOFF），有提交时再上电，空闲约 5 W。没有这版 PhxBringup 时该参数无效果。
- **CPU 调频**：`tools/cppc` + nullarc PR #21 的 `PhxCPPC.kext`，在 `tools/powerbar` 菜单里选模式。
- **GPU 时钟门控**：nullarc 让 `RLC_CGTT_MGCG_OVERRIDE` 保持复位值、CGCG/CGLS 关闭。`tools/gpucg/gpucg.sh all` 按 Linux `gfx_v11_0_update_gfx_clock_gating()` 的顺序打开，SoC 封装空闲 8.8 W → 约 6.8 W，桌面和视频无可见影响。`touch /Users/Shared/gpu/gpucg-off` 可跳过。
- **GPU 限频**：nullarc 让 GFX 时钟固定 2600 MHz；通过 SMU `SetSoftMaxGfxClk(800)` 空闲功耗从约 50 W 降到约 20 W，桌面与视频无可见影响。

## 致谢

[acidanthera](https://github.com/acidanthera)（OpenCore、Lilu、VirtualSMC、AppleALC、NVMeFix、BrightnessKeys、RestrictEvents、VoodooPS2、BlueToolFixup）、[VoodooI2C](https://github.com/VoodooI2C/VoodooI2C)、nullarc（luuumi-dev 等）、[kevin8717/TongFang-7840HS-Hackintosh](https://github.com/kevin8717/TongFang-7840HS-Hackintosh)（本 EFI 的起点，PhxXhciKick 来自该仓库，MIT）、Arxusion、laobamac、trulyspinach、MiniYv、dhinakg。

各第三方组件遵循其各自许可证；本仓库原创部分（SSDT、tools、补丁本身）以 MIT 发布。

---

## English

OpenCore 1.0.8 EFI for the MECHREVO WUJIE15XA (Ryzen 7 8745HS, Radeon 780M) running macOS 26 Tahoe.
Works: 780M Metal acceleration via nullarc, external displays on HDMI and USB-C (see below), MT7922 Wi-Fi/BT, YT6801 Ethernet (DEXT, `dk=0x8001`), audio, trackpad, battery/AC, brightness keys, NVMe power management.
Sleep works as hibernation (S4): `WujieSleepPolicy.kext`, the ACPI `XS3`->`_S3` patch, OpenCore `HibernateMode=Auto`, the patched nullarc kexts from the `hibernate-resume` branch of QiRanChenk/nullarc and `tools/phxwake`; see the Chinese section above. Not working: S3 (the firmware has none).
`PhxBringup.kext`, `AMFIPass.kext` and `SimpleHDA.kext` are not redistributed — download them from upstream (links above).
SMBIOS fields are blank: generate your own for `MacBookPro16,1`.
Source patches for the modified GPL/BSD kexts are in `patches/`.
`WujieXhciIntx.kext` (source in `src/`) switches the AMD xHCI controllers from MSI to legacy INTx so HID events raise interrupts without polling (`phxkick=0 wujiexhci=1`).
`tools/gpucg` enables 780M clock gating (about 2 W less at idle). Do not keep `debug=0x100` for daily use: a panic then halts with all cores spinning and drains the battery.
Internal panel HiDPI: the `scaled-modes` branch of QiRanChenk/nullarc adds 1280x800, 1440x900 and 1920x1200 HiDPI (the larger modes are rendered at 2880x1800 / 3840x2400 and downscaled by the DCN scaler; `-phxhidpioff`, `-phxscaleoff` turn them off).
macOS updates (26.7.2 -> 26.7.3 tested): the OpenCore kexts and the Aux KC survive, but the update rebuilds `CoreTypes.bundle/Contents/Library` and deletes nullarc's `PhxGPU` (Metal plugin + Mesa), so WindowServer asserts `Failed to create MetalDevice` and falls back to the firmware framebuffer. `tools/phxboot/phxboot-autorestore.patch` makes `phxboot.sh` restore it at boot from a copy it keeps up to date.


### External display (HDMI)

The HDMI port and DisplayPort on the USB-C port (DP alt mode; both at once with the boot-arg `phxfb3=1`, otherwise one at a time) work as a real second display (extended desktop, hot-plug, display sleep, clamshell). It needs the `hdmi-fb2` branch of [QiRanChenk/nullarc](https://github.com/QiRanChenk/nullarc) (PhxAccel with a second framebuffer, boot-arg `phxfb2=1`) and `tools/hdmi` (a root daemon that loads Linux's DMUB firmware, programs display pipe 1 from the monitor's EDID and reports the mode to the framebuffer). Limits: 8 bpc RGB, pixel clock up to 340 MHz, HDMI audio through VoodooHDA restricted to the Radeon audio function, tested on this DCN 3.1.4 machine with two monitors only. See the Chinese section above for the details and pitfalls.
