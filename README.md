# ImmortalWrt for Cudy TR3000 (256MB v1)

[![Build Firmware](https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/actions/workflows/build-firmware.yml/badge.svg)](https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/actions/workflows/build-firmware.yml)
[![Build U-Boot](https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/actions/workflows/build-uboot.yml/badge.svg)](https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/actions/workflows/build-uboot.yml)

为 **Cudy TR3000 (256MB v1)** 定制的 ImmortalWrt 固件与 DHCP U-Boot 自动编译仓库。

- 固件源码：官方 [immortalwrt/immortalwrt](https://github.com/immortalwrt/immortalwrt) `openwrt-25.12` 分支
- U-Boot 源码：[weekdaycare/bl-mt798x-dhcpd](https://github.com/weekdaycare/bl-mt798x-dhcpd)（带 DHCP + Web 恢复界面）
- 默认主题：[anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage)

> 参考项目：[weekdaycare/immortalwrt-mt7981-cudy-tr3000](https://github.com/weekdaycare/immortalwrt-mt7981-cudy-tr3000)
> 区别：本项目用官方 ImmortalWrt 源码（官方 25.12 已原生支持 TR3000 全系），无需第三方 fork。

---

## 硬件参数

| 项目 | 参数 |
| --- | --- |
| SoC | MediaTek MT7981B (Filogic 820，双核 A53 @1.3GHz) |
| 内存 | 512MB DDR3 |
| 闪存 | 256MB SPI-NAND |
| 无线 | MT7976C (Wi-Fi 6, AX3000) |
| 网口 | 1× 2.5G WAN + 1× 1G LAN |
| USB | 1× USB 3.0 |

本仓库只针对 **256MB 闪存版本**（512MB 内存）。128MB 闪存版本请勿刷入，两者分区布局不同。

---

## 默认地址

刷完固件后，路由器的管理地址是：

| 用途 | 地址 |
| --- | --- |
| LuCI 管理界面 | **http://10.10.14.1** |
| SSH | `ssh root@10.10.14.1` |
| DHCP 池 | `10.10.14.100` ~ `10.10.14.249` |

出厂默认是 `192.168.1.1`。本固件用**官方 Kconfig 机制**改成 `10.10.14.1`，
`config/256m.config` 里这四行是关键：

```
CONFIG_IMAGEOPT=y
CONFIG_PREINITOPT=y
CONFIG_TARGET_DEFAULT_LAN_IP_FROM_PREINIT=y
CONFIG_TARGET_PREINIT_IP="10.10.14.1"
CONFIG_TARGET_PREINIT_BROADCAST="10.10.14.255"
```

工作方式：启用 `TARGET_DEFAULT_LAN_IP_FROM_PREINIT` 后，
`package/base-files/Makefile:96` 会生成 `/etc/board.d/99-lan-ip`，
首次启动时把 `10.10.14.1` 直接写进 `board.json` 的 `network.lan.ipaddr`，
`/bin/config_generate` 照着 board.json 生成 `/etc/config/network`。
**不是刷完再改，而是一生成就是对的。**

> 前两行（`IMAGEOPT` / `PREINITOPT`）是菜单可见性开关，本身不改变镜像内容，
> 只是让后面两项能在 menuconfig 里看到。你这台机器原有的 preinit 各项都是显式值，不受影响。

另外 `files/etc/uci-defaults/99-set-default-lan-ip` 作为**兜底**保留：
万一哪天 board.d 机制失效，它会在首次启动时再检查一次。它只在自己是
出厂默认值（`192.168.1.1` 或空）时才改，所以你在 LuCI 里手动改过地址后，
重刷固件不会被覆盖回去。

三层保障：

1. **board.d/99-lan-ip**（官方机制，正常生效）
2. **uci-defaults 兜底**（前者万一失效时补救）
3. **编译期校验**：`build-firmware.yml` 在 `make defconfig` **之后**检查
   `.config` 里 `CONFIG_TARGET_PREINIT_IP` 是否真的还是 `"10.10.14.1"`。
   这一步很关键——`IMAGEOPT` / `PREINITOPT` 若没生效，这两个符号的 prompt 不可见，
   `defconfig` 会把它们静默重置回 `192.168.1.1`；只在前者之前 grep 是查不出来的。
   两种机制都失效时直接中止编译，不会让你刷完才发现地址没变。

> 为什么 `IMAGEOPT` 必须显式打开：它由 `scripts/package-metadata.pl:353` 动态生成，
> 内容是 `menuconfig IMAGEOPT` + `default n`，且**没有任何前置依赖**。
> 它默认关闭，而 `TARGET_DEFAULT_LAN_IP_FROM_PREINIT` 的 prompt 写的是
> `if IMAGEOPT`——所以不显式打开 `IMAGEOPT`，后面那几个选项在 menuconfig 里根本看不见。

> **U-Boot 的 192.168.1.1 是另一回事。** 那个地址是 bootloader 自己起的，
> 只在按住 reset 上电进恢复界面时存在，刷完固件进系统后就不存在了。

DHCP 池不用单独配：`/etc/config/dhcp` 里只有 `start=100 / limit=150`，
dnsmasq 启动时用 `ipcalc` 按 LAN 网段自动算出 `10.10.14.100-249`。

---

## 目录结构

```
.
├── .github/workflows/
│   ├── build-firmware.yml    # 固件编译（手动触发 / API 触发）
│   └── build-uboot.yml       # DHCP U-Boot 编译
├── config/
│   └── 256m.config           # 固件配置（由 make menuconfig 生成）
├── files/                    # 自定义 overlay（会被覆盖进固件 rootfs）
│   └── etc/uci-defaults/
│       └── 99-set-default-lan-ip   # 把默认 LAN 地址改成 10.10.14.1
├── diy-part1.sh              # feeds update 之前执行：加第三方包 + 装 files/
├── diy-part2.sh              # defconfig 之前执行：源码微调
├── feeds.conf.default        # feed 源（可选覆盖）
├── package/                  # 本地私有包（可选）
├── LICENSE
└── README.md
```

---

## 使用方式

### 1. Fork / Clone 本仓库

```bash
git clone https://github.com/<你的用户名>/<仓库名>.git
cd <仓库名>
```

### 2. 修改 README 里的 badge 用户名

把 `README.md` 顶部两处 `USERNAME/REPO` 换成你自己的。

### 3. 编译固件

到 GitHub 仓库页面 → **Actions** → 左侧 **Build Cudy TR3000 256MB Firmware** → **Run workflow**：

| 输入 | 说明 |
| --- | --- |
| `repo` | 源码地址，默认官方 immortalwrt |
| `branch` | 分支，默认 `openwrt-25.12` |
| `commit` | 指定 commit，留空用最新 |
| `release` | 编译完是否发 Release，默认 `true` |
| `prerelease` | 是否标为预发布 |

首次编译约 3~5 小时（GitHub 免费 runner 2 核），后续有 ccache 缓存会快很多。
产物在 Release 里，文件名形如：

```
immortalwrt-mediatek-filogic-20261202-cudy_tr3000-256mb-v1-squashfs-sysupgrade.bin
```

### 4. 编译 DHCP U-Boot

**Actions** → **Build DHCP U-Boot (mt7981)** → **Run workflow**，默认参数即可。
产物：

```
fip-mt7981_cudy_tr3000-v1-256mb_2025-Yuzhii-dhcpd-fixed-parts_md5-xxxxxxxx.bin
bl2-mt7981_cudy_tr3000-v1-256mb_2025_md5-xxxxxxxx.bin
```

### 5. 本地编译（可选）

```bash
sudo apt update
sudo apt install -y ack antlr3 asciidoc autoconf automake autopoint binutils bison \
  build-essential bzip2 ccache clang cmake cpio curl device-tree-compiler ecj fastjar \
  flex gawk gettext gcc-multilib g++-multilib git gperf haveged help2man intltool \
  lib32gcc-s1 libc6-dev-i386 libelf-dev libglib2.0-dev libgmp3-dev libltdl-dev \
  libmpc-dev libmpfr-dev libncurses-dev libpython3-dev libreadline-dev libssl-dev \
  libtool libyaml-dev lld llvm lrzsz msmtp nano ninja-build p7zip p7zip-full patch \
  pkgconf python3 python3-pip python3-ply python3-docutils python3-pyelftools \
  qemu-utils re2c rsync scons squashfs-tools subversion swig texinfo uglifyjs \
  upx-ucl unzip vim wget xmlto xxd zlib1g-dev zstd

git clone https://github.com/immortalwrt/immortalwrt -b openwrt-25.12 --single-branch
cd immortalwrt

# 把本仓库的脚本和配置拷进去
cp ../<仓库名>/diy-part1.sh .
cp ../<仓库名>/diy-part2.sh .
cp ../<仓库名>/feeds.conf.default .
./diy-part1.sh
./scripts/feeds update -a && ./scripts/feeds install -a
./diy-part2.sh

cp ../<仓库名>/config/256m.config .config
make defconfig
make download -j$(nproc)
make -j$(nproc) CC="ccache gcc" CXX="ccache g++"
```

> 内存 <8GB 的机器建议 `-j2` 或加 swap，否则容易 OOM。

编译 U-Boot：

```bash
sudo apt install -y build-essential bison flex device-tree-compiler \
  gcc-aarch64-linux-gnu libssl-dev dos2unix qemu-user-static python3 python-is-python3

git clone --depth 1 https://github.com/weekdaycare/bl-mt798x-dhcpd
cd bl-mt798x-dhcpd
SOC=mt7981 BOARD=cudy_tr3000-v1-256mb VERSION=2025 MULTI_LAYOUT=0 ./build.sh
ls output/
```

---

## 刷机步骤

> ⚠️ **刷机有风险，操作前请务必备份原厂固件（尤其 Factory 分区里的无线校准数据）。**

### 前置：从原厂固件刷入

Cudy TR3000 原厂固件需要先解锁才能刷 OpenWrt 系固件。任选其一：

1. **官方中间固件法**：先刷 Cudy 官网提供的 OpenWrt 过渡固件（`TR3000-...-openwrt-...bin`），再刷本项目固件。
2. **U-Boot 法**：拆机接串口，按 MediaTek BootROM 流程刷入 DHCP U-Boot（见下）。

### 刷 DHCP U-Boot

拿到 Release 里的 `fip-*.bin`：

```bash
# 方法 A：已有 OpenWrt/ImmortalWrt 系统，SSH 进入后
scp bl2-mt7981_cudy_tr3000-v1-256mb_*.bin fip-mt7981_cudy_tr3000-v1-256mb_*.bin root@192.168.1.1:/tmp/
ssh root@192.168.1.1
cat /proc/mtd                    # 先确认分区名，应为 BL2 和 FIP
mtd write /tmp/bl2-*.bin BL2     # BL2  @ 0x0      (1MB)
mtd write /tmp/fip-*.bin FIP     # FIP  @ 0x3c0000 (2MB)
reboot
```

> 部分机型需要用 `mtd write` 写整个 bootloader 区域，具体分区名以 `cat /proc/mtd` 为准。

刷好后断电，**按住 reset 键上电**，指示灯快闪后松开，网线接 LAN 口，
浏览器打开 **http://192.168.1.1** 进入 U-Boot Web 恢复界面。
电脑网卡设为 DHCP 或静态 `192.168.1.2/24`。

### 刷固件

在 U-Boot Web 界面 → **Upload** → 选择 `*squashfs-sysupgrade.bin` → 等待约 2 分钟自动重启。

默认管理地址：**http://10.10.14.1**，首次登录无密码。

> U-Boot Web 恢复界面的 **192.168.1.1** 是 bootloader 自己起的地址，和固件无关；
> 刷完固件后那个地址就不存在了，访问路由器要用 **10.10.14.1**。
> DHCP 池按新网段自动算成 `10.10.14.100-249`，客户端重新拿一次 IP 即可。

---

## 软件源配置（apk）

ImmortalWrt 25.12 使用 **apk** 而不是 opkg，源配置文件在设备上：

```
/etc/apk/repositories.d/distfeeds.list     # 官方源，由固件构建时生成
/etc/apk/repositories.d/customfeeds.list   # 用户自定义源，默认为空
/etc/apk/keys/                             # 仓库签名公钥
```

### 固件内置的默认源

构建时由 `feeds.conf.default` 的 feed 列表 + `VERSION_REPO` 自动生成，本固件的内容是：

```
https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT/targets/mediatek/filogic/packages/packages.adb
https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/base/packages.adb
https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/luci/packages.adb
https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/packages/packages.adb
https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/routing/packages.adb
https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/telephony/packages.adb
```

> `CONFIG_VERSIONOPT` 未启用时，`VERSION_REPO` 默认就是
> `https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT`，与 ImmortalWrt 官方发布版完全一致，
> **不需要手工改**。要换别的源再往下看。

### 关于签名密钥

固件已内置两个公钥在 `/etc/apk/keys/`（由 `openwrt-keyring` 包安装）：

```
immortalwrt-25.12.pem
openwrt-25.12.pem
```

它们同时覆盖 ImmortalWrt 与 OpenWrt 官方仓库的签名，
所以**正常刷机后 `apk update` 直接能用，不需要手动导密钥**。

如果换用第三方自建仓库后报 `UNTRUSTED signature`，才需要把对方的公钥放进
`/etc/apk/keys/`（PEM 格式，文件名任意，惯例用 `<仓库名>.pem`）。

### 常用操作

```sh
apk update                    # 刷新索引
apk add <包名>                 # 安装
apk del <包名>                 # 卸载
apk upgrade                   # 升级全部
apk search <关键词>            # 搜索
apk info -L <包名>             # 查看包内文件
```

### 换国内镜像（可选）

官方源在国内偏慢。**南京大学镜像**实测内容与官方完全一致（`packages.adb` 的 sha256 相同），速度快约 **30 倍**：

```sh
cp /etc/apk/repositories.d/distfeeds.list /etc/apk/repositories.d/distfeeds.list.bak
sed -i 's|https://downloads.immortalwrt.org|https://mirror.nju.edu.cn/immortalwrt|g' \
    /etc/apk/repositories.d/distfeeds.list
apk update
```

改完后的内容：

```
https://mirror.nju.edu.cn/immortalwrt/releases/25.12-SNAPSHOT/targets/mediatek/filogic/packages/packages.adb
https://mirror.nju.edu.cn/immortalwrt/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/base/packages.adb
https://mirror.nju.edu.cn/immortalwrt/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/luci/packages.adb
https://mirror.nju.edu.cn/immortalwrt/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/packages/packages.adb
https://mirror.nju.edu.cn/immortalwrt/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/routing/packages.adb
https://mirror.nju.edu.cn/immortalwrt/releases/25.12-SNAPSHOT/packages/aarch64_cortex-a53/telephony/packages.adb
```

实测速度（801 KB 的 `packages.adb`，同一台机器同一时段）：

| 源 | 耗时 | 速度 |
| --- | --- | --- |
| `downloads.immortalwrt.org` | 10.85 s | 73.9 KB/s |
| `mirror.nju.edu.cn` | 0.33 s | 2.4 MB/s |

> **镜像可用性（2026-12 实测）**
>
> | 镜像 | 状态 |
> | --- | --- |
> | `mirror.nju.edu.cn/immortalwrt` | 可用，`packages.adb` 与官方 sha256 完全一致 |
> | `mirrors.ustc.edu.cn/immortalwrt` | 可用，但**只有 25.12.0/1/2，没有 `25.12-SNAPSHOT` 目录** |
> | 清华 / 北外 | 403，限制非常用 UA，别用 |
>
> 南大镜像对新 UA 会回一个 `Set-Cookie: bcheck=true` 的 302 自跳转，
> 用浏览器或 `curl -L -c/-b` 带 cookie 才正常；裸 `wget` 可能陷入重定向循环。
>
> 从原厂固件或其他发行版迁移过来，先清掉旧的 opkg 配置：`rm -rf /etc/opkg /etc/opkg.conf`。

### 注意：feed 里没有 video

ImmortalWrt 官方的 `video` feed 在上游 `downloads.immortalwrt.org` 上**已经不存在**
（`packages/aarch64_cortex-a53/video/packages.adb` 返回 404），所以本仓库的
`feeds.conf.default` 里**不含 video feed**。本固件也没有选中任何来自 video 的包，
不影响使用；如果以后要加视频类软件，需要自己从源码编。

---

## 温度与散热

TR3000 **没有风扇**，靠外壳被动散热。固件已内置内核温控支持
（`kmod-hwmon-core`、`kmod-thermal`），刷完可以直接读温度：

```sh
# 各温区的当前温度（单位：毫摄氏度）
for z in /sys/class/thermal/thermal_zone*; do
  echo "$(cat $z/type): $(($(cat $z/temp) / 1000)) °C"
done

# 也可以用 sensors（需装 lm-sensors 的 openwrt 版）
apk add lm-sensors && sensors
```

日常参考：

| 温度 | 状态 |
| --- | --- |
| < 60 °C | 正常 |
| 60 ~ 75 °C | 负载偏高，属正常范围 |
| > 80 °C | 需要注意散热（垫高、避免密闭） |

需要历史曲线和网页图表，可自行加装：

```sh
apk add luci-app-statistics collectd-mod-thermal collectd-mod-sensors
```

> 本固件默认**不包含** `luci-app-fan` / `kmod-hwmon-pwmfan` / `fan2go`——
> 机器没有风扇，这些包没有意义。

---

## 默认配置说明

- 主题：**Vantage 1.3.0**（`luci-theme-vantage` + `luci-app-vantage` + `luci-app-vantage-traffic`，含中文语言包）
- 包管理器：**apk**（ImmortalWrt 25.12 默认，非 opkg）
- Web 服务器：`uhttpd` + `uhttpd-mod-ubus`
- 无线：`wpad-openssl`
- 共 **385** 个软件包（其中 356 个是独立软件包，29 个是包内编译子选项），按实机路由器（kwrt OpenWrt 25.12，288 个包）逐项复刻，缺口用上游等价件替代

### 核心内置

| 类别 | 包 |
| --- | --- |
| LuCI 基础 | `luci-app-firewall`、`luci-app-package-manager`、`luci-app-cpufreq` |
| 代理分流 | `luci-app-openclash`（依赖 kmod-tun / kmod-nft-tproxy / kmod-inet-diag / ruby / ruby-yaml / dnsmasq-full 全齐） |
| 网络加速 | `luci-app-sqm`（kmod-sched-cake + kmod-ifb）、`kmod-tcp-bbr` |
| 端口映射 | `luci-app-upnp` + `miniupnpd-nftables` |
| 流量统计 | `luci-app-wifihistory`、`luci-app-nlbwmon` |
| 应用过滤 | `luci-app-appfilter` + `appfilter` + `kmod-oaf`（**即路由器上 kwrt `luci-app-oaf` 的上游实现**） |
| 文件管理 | `luci-app-filemanager`、`luci-app-commands`、`luci-app-ttyd`、`luci-app-uhttpd` |
| 运维 | `luci-app-watchcat`、`luci-app-advanced-reboot`、`zram-swap`、`kmod-mtd-rw`、`coremark` |
| 温度监控 | `luci-app-statistics`、`collectd-mod-thermal`、`collectd-mod-sensors`、`lm-sensors`（**无风扇，靠被动散热，需要能看温度**） |
| 存储/工具 | `block-mount`、`automount`、`ubi-utils`、`uboot-envtools`、`openssh-sftp-server`、`btop`、`htop`、`nano` |
| 设备驱动 | `kmod-usb3`、`kmod-mt7915e`、`kmod-mt7981-firmware`、`mt7981-wo-firmware` |

### 与路由器原环境的差异（有意为之）

| 路由器原包（kwrt 私有） | 本固件替代方案 | 说明 |
| --- | --- | --- |
| `luci-app-oaf` | `luci-app-appfilter` + `appfilter` | appfilter 就是 OAF 的上游，功能一致 |
| `luci-app-advancedplus` | `luci-app-commands` + `luci-app-uhttpd` | ipk 安装/UHTTPD 看门狗拆成 LUCI 原生两个页面 |
| `luci-app-syscontrol` | `luci-app-advanced-reboot` + `zram-swap` + `luci-app-watchcat` | 重启/释放内存/日志分别有对应 |
| `luci-app-sysctl` | `procps-ng-sysctl` | 内核参数直接在 SSH 里改 |
| `luci-app-crontab-wizard` | `luci-mod-system` 自带 `system/crontab` | 系统 → 计划任务，标准界面已有 |
| `luci-app-footstrap-files` | `luci-app-filemanager` + `luci-app-commands` | 文件编辑 |
| `luci-app-ap-modem` | `kmod-usb-net-rndis` + `kmod-usb-net-cdc-ncm` + `usb-modeswitch` | 内核层支持 USB 网络共享 |
| `luci-app-fan` | —（不替代） | TR3000 无风扇，温控由内核 thermal 处理，`kmod-hwmon-pwmfan` 未选中 |
| `luci-app-oui` | —（不替代） | 上游 immortalwrt luci / packages feed 里没有此包（25.12.2 索引查无），配置也未选中 |
| `luci-app-vantage-traffic` | 上游 vantage 仓库自带 1.3.0 | 已启用 |
| `luci-lib-fs` / `my-default-settings` | — | kwrt 自建库/默认设置，不替代 |

### 已知差异

- 路由器原用 **opkg**，本固件用 **apk**（ImmortalWrt 25.12 默认）。刷机后原来的 opkg 源配置需改为 apk 源。
- 路由器原用 nginx + uwsgi 那套 Web 栈，本固件用轻量的 uhttpd。

需要增减软件包：改 `config/256m.config`，或本地 `make menuconfig` 后把 `.config` 覆盖回去。

---

## U-Boot 参数说明

`build-uboot.yml` 里用的是这条命令：

```bash
SOC=mt7981 BOARD=cudy_tr3000-v1-256mb VERSION=2025 MULTI_LAYOUT=0 ./build.sh
```

| 参数 | 含义 |
| --- | --- |
| `SOC` | `mt7981` |
| `BOARD` | `cudy_tr3000-v1-256mb`（256MB 单分区布局） |
| `VERSION` | `2025` → ATF/U-Boot 20250711 |
| `MULTI_LAYOUT` | `0` = 单分区；`1` = 多布局（128MB 用） |
| `FIXED_MTDPARTS` | 默认 `1`，固定分区表 |

分区表（`mt7981_cudy_tr3000-v1-256mb_defconfig` 内）：

```
nmbm0:1024k(bl2),512k(u-boot-env),2048k(Factory),256k(bdinfo),2048k(fip),-(ubi)
```

U-Boot 默认 IP：`192.168.1.1`，TFTP 服务器 `192.168.1.2`。

---

## 常见问题

**Q: 编译时 Rust 报错 / 下载 LLVM 卡住？**
`diy-part2.sh` 已把 `llvm.download-ci-llvm` 改成 `false`。若仍失败，在 `config/256m.config` 里关掉所有 rust 包。

**Q: `tools/llvm-bpf` 编译卡住好几个小时？**
这是 25.12 的坑：`toolchain/Config.in:328` 的 `HAS_PREBUILT_LLVM_TOOLCHAIN` 靠检测源码树根目录的
`llvm-bpf/.llvm-version` 是否存在来判断，没有这个文件就会从源码编译整个 LLVM 21（4185 个 CMake 目标）。
workflow 里已内置「🧠 预装 llvm-bpf」步骤自动下载官方预编译包并建软链，正常不会踩到。
本地编译可手动执行：

```bash
curl -fL -o /tmp/llvm-bpf.tar.zst \
  https://downloads.immortalwrt.org/releases/25.12.2/targets/mediatek/filogic/llvm-bpf-21.1.6.Linux-x86_64.tar.zst
mkdir -p staging_dir/host
tar --zstd -xf /tmp/llvm-bpf.tar.zst -C staging_dir/host/
ln -sfn staging_dir/host/llvm-bpf llvm-bpf
```

**Q: `recursive dependency detected! symbol PACKAGE_openappid depends on PACKAGE_openappid`？**
无害警告，来自上游 openappid 包，`make defconfig` 仍会正常生成 `.config`。

**Q: 编译 OOM？**
GitHub runner 只有 7GB 内存，本项目已用 `-j$(nproc)` + ccache；本地编译建议加 swap 或降 `-j`。

**Q: 25.12 是 apk 还是 opkg？**
默认 **apk**（`CONFIG_USE_APK=y`）。想用 opkg 需在 `.config` 里关掉 `CONFIG_USE_APK`。

**Q: 128MB 版本能刷吗？**
**不能。** 本配置 `IMAGE_SIZE=235520k`，128MB 机型会直接刷砖。

---

## 致谢

- [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)
- [weekdaycare/bl-mt798x-dhcpd](https://github.com/weekdaycare/bl-mt798x-dhcpd) — DHCP U-Boot
- [weekdaycare/immortalwrt-mt7981-cudy-tr3000](https://github.com/weekdaycare/immortalwrt-mt7981-cudy-tr3000) — 本项目结构参考
- [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage) — 默认主题
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) — CI 模板来源

## License

[MIT](LICENSE)
