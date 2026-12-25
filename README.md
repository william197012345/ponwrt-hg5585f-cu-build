# PonWrt 云编译仓库（烽火 HG5585F-CU 联通版，Airoha AN7581）

在 GitHub Actions 里按需编译 **pbs05/ponwrt（ImmortalWrt 系）** 固件，机型固定为
`fiberhome_hg5585f-cu`（原装联通版 HG5585F），插件在跑之前自己勾。

> **固件默认值**：首启 LAN 地址 `192.168.2.1/24`，LuCI / SSH 用户名 `root`，密码 `root`；时区 `Asia/Shanghai`（UTC+8）；2.4G / 5G WiFi 管制域默认 `US`（5G 可开 160MHz）；软件源默认使用南京大学镜像 `mirrors.nju.edu.cn/immortalwrt/snapshots`（6 个 `packages.adb` 源）。
> 有线口角色由运行时的 `wan_port` 选项决定：
> - `lan1`（默认，同旧仓库）：`LAN1 = WAN`（DHCP），`LAN2 / LAN3 / LAN4 = LAN`；
> - `pon0`：内置 PON 光口作 WAN（默认 DHCP，可在 LuCI 改成 PPPoE），`LAN1 ~ LAN4` 全部归 LAN。
>
> 由 `files/wan-lan1` 或 `files/wan-pon0` 里的 `99-zz-ponwrt-defaults` 在首次启动时写入，后续可自行在 LuCI 修改。
>
> **LuCI 增强**：左侧「系统 → 软件」已打包（`luci-app-package-manager`，自动适配 apk/opkg）；首页概览新增「硬件状态」区块，显示 CPU / CPU Die / WiFi 温度与 NPU 运行状态、固件版本、核心数。

---

## 一、这里有什么

```
.
├── .github/workflows/build.yml        # 工作流本体（手动触发）
├── configs/
│   ├── base.config                    # 平台、squashfs、ccache、中文界面
│   └── plugins/
│       ├── passwall-core.config       # PassWall 标准档：仅 Sing-Box 内核 / SmartDNS（不含 Xray、haproxy、NaiveProxy）
│       ├── passwall-full.config       # PassWall 全档增量：Hysteria2 / ShadowTLS / Brook
│       ├── openclash.config           # OpenClash（含 ruby 依赖 + 内置 Clash.Meta 核心）
│       ├── istore.config              # iStore 软件中心
│       ├── adguardhome.config         # AdGuard Home
│       ├── zerotier.config            # ZeroTier
│       ├── upnp-wol-ddns.config       # UPnP / 网络唤醒（DDNS 已默认取消）
│       ├── diskman.config             # DiskMan 磁盘管理
│       └── diag-tools.config          # ttyd 网页终端 + iperf3 / tcpdump / htop / nano
├── packages/
│   └── openclash-core-meta/
│       └── Makefile                   # 预编译 Clash.Meta(mihomo) aarch64 核心小包定义
├── files/
│   ├── common/
│   │   ├── etc/apk/repositories.d/distfeeds.list          # 软件源：南大镜像（6 个 packages.adb 源）
│   │   ├── usr/bin/hg5585f-status                         # CPU/WiFi 温度与 NPU 状态采集脚本
│   │   ├── www/luci-static/resources/view/status/include/15_hg5585f_status.js  # 概览「硬件状态」
│   │   └── usr/share/rpcd/acl.d/luci-hg5585f-status.json  # 概览状态脚本 ACL
│   ├── wan-lan1/etc/uci-defaults/99-zz-ponwrt-defaults   # lan1=WAN 的默认脚本
│   └── wan-pon0/etc/uci-defaults/99-zz-ponwrt-defaults   # pon0=WAN 的默认脚本
└── scripts/
    ├── gen-config.sh                  # 插件勾选 → .config 种子 + 期望包清单
    └── verify-config.sh               # defconfig 后逐项断言，被裁掉就停
```

设计取舍：

- **不 fork 上游源码。** 仓库里只有配置和工作流，编译时 `git clone --depth=1 -b master pbs05/ponwrt`。
- **不允许「静默缺插件」。** `gen-config.sh` 写出期望清单，`defconfig` 后 `verify-config.sh` 逐项比对，少一项就中止。
- **OpenClash 自带核心。** 勾选 OpenClash 时把官方预编译 aarch64 核心（静态链接）装到 `/etc/openclash/core/clash_meta`，开机即用，不依赖机器联网下载。
- **packages 源锁定 `openwrt-25.12`。** 上游 `master` 已移除 `lang/rust`（PonWrt 的 `airoha-pon-daemons` 需要）；该分支里 `sane-daemon` / `tvheadend` 的 `scanner` / `dvb` 用户组缺少数字 GID，工作流会在 feeds update 后自动补齐为 `47` / `49`，与 PonWrt 的 `hardware-support` 一致。
- **端口角色直接改上游 `02_network`。** `wan_port=lan1` 时在构建期把 `target/linux/airoha/an7581/base-files/etc/board.d/02_network` 中 HG5585F-CU 的 LAN/WAN 角色改成 `lan2 lan3 lan4` / `lan1`，避免在 board.d 里重复调用 `ucidef_set_interfaces_lan_wan` 造成 `board.json` 端口数组重复（LuCI 端口状态每个口显示两份）。

## 二、怎么用

1. 本仓库 **Actions** → 左侧 **Build PonWrt HG5585F Firmware** → **Run workflow**。
2. 选 `wan_port`（默认 `lan1`）、`passwall`（默认 `standard`）、是否 `openclash`（默认开）等，点 Run。
3. 等编译结束：在该次运行页面底部下载 Artifact，或在 **Releases** 下载固件与 `sha256sums`、`*.manifest`。

| 输入 | 默认 | 说明 |
|---|---|---|
| `wan_port` | `lan1` | `lan1`：lan1 作 WAN；`pon0`：光口 pon0 作 WAN |
| `passwall` | `standard` | `none / standard / full`；只内置 Sing-Box 内核 + SmartDNS |
| `openclash` | `true` | 集成 OpenClash + 内置 Clash.Meta 核心 |
| `istore` | `false` | iStore 软件中心 |
| `adguardhome` | `false` | AdGuard Home |
| `zerotier` | `false` | ZeroTier |
| `upnp_wol_ddns` | `true` | UPnP / WOL（DDNS 已默认取消；需要可在 extra_packages 加回） |
| `diskman` | `true` | DiskMan |
| `diag_tools` | `true` | ttyd + 诊断命令 |
| `initramfs` | `true` | 同时产出 recovery 内存版 |
| `extra_packages` | 空 | 额外包，空格分隔；`!包名` 强制排除 |
| `source_ref` | `master` | PonWrt 分支或提交 |
| `publish_release` | `true` | 是否发布 Release |

## 三、校验与产物

- 产物目录：`bin/targets/airoha/an7581/`，包括 `*-squashfs-sysupgrade.itb`（正式固件）、recovery 内存版、`sha256sums`、`*.manifest` 等（实际文件名以编译产出为准）。
- manifest 强校验：`luci-app-passwall`、`sing-box` 必须在；`xray-core`、`xray-plugin` 不许出现；LuCI 网页栈 `uhttpd`、`uhttpd-mod-ubus`、`luci-mod-admin-full`、`luci-theme-argon`（Argon 主题）、`luci-app-package-manager` 与中文语言包必须在；OpenClash 勾选时必须含 `openclash-core-meta`；默认脚本必须存在、可执行且 `WAN_MODE` 与所选 `wan_port` 一致。
- 缓存：ccache + `dl/` 编译失败也会保存，第二次编译明显更快。

## 四、刷机提醒

HG5585F 是 AN7581 光猫，首次刷 PonWrt 涉及原厂分区、U-Boot 引导链等步骤，**务必先按 PonWrt 仓库与 HG5585F 社区刷机指南备份原厂分区（factory 校准数据等）**，再刷入 `sysupgrade.itb` 或 recovery 镜像；本仓库只负责按配置产出固件，不替代刷机流程。

## 五、致谢

- 上游固件：[pbs05/ponwrt](https://github.com/pbs05/ponwrt)
- 工作流骨架沿用自同账号的 ZWRT 云编译仓库（`zwrt-d840n-build`）
