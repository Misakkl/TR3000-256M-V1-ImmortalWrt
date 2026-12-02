# 上传到 GitHub 操作指引

## 一、本地先确认文件齐全

当前目录结构：

```
tr3000-repo/
├── .github/workflows/build-firmware.yml   # 固件编译
├── .github/workflows/build-uboot.yml      # DHCP U-Boot 编译
├── config/256m.config                     # 固件配置（已实测可选中目标设备）
├── diy-part1.sh                           # 加 Vantage 主题
├── diy-part2.sh                           # 加日期后缀 / 关 rust llvm 下载
├── feeds.conf.default
├── README.md
├── LICENSE
└── .gitignore
```

---

## 二、在 GitHub 网页上建仓库

1. 打开 https://github.com/new
2. **Repository name** 填 `immortalwrt-cudy-tr3000`（或你喜欢的名字）
3. 选 **Public**（Actions 免费额度更多）
4. **不要**勾选 "Add a README file"、"Add .gitignore"、"Choose a license"（我们本地已有）
5. 点 **Create repository**

---

## 三、首次上传（在本机 PowerShell 里跑）

```powershell
cd "C:\Users\xiuch\Documents\工作\tr3000-repo"

git init
git branch -M main
git add .
git commit -m "init: ImmortalWrt for Cudy TR3000 256MB v1 (Vantage theme + DHCP U-Boot)"

# 把 USERNAME 换成你的 GitHub 用户名，REPO 换成仓库名
git remote add origin https://github.com/USERNAME/REPO.git
git push -u origin main
```

> 如果 push 报 `Authentication failed`，用 Personal Access Token 代替密码：
> GitHub → Settings → Developer settings → Personal access tokens → Tokens (classic) → Generate new token，
> 勾 `repo` + `workflow` 权限。push 时用户名填 GitHub 用户名，密码粘贴 token。

---

## 四、上传后要做的事

### 1. 改 README 里的 badge 链接

把 `README.md` 顶部两处 `USERNAME/REPO` 替换成真实地址：

```
https://github.com/USERNAME/REPO/actions/workflows/build-firmware.yml/badge.svg
https://github.com/USERNAME/REPO/actions/workflows/build-uboot.yml/badge.svg
```

改完再 `git commit -m "docs: fix badge urls" && git push`。

### 2. 开启 Actions 写权限（发 Release 需要）

仓库 → **Settings** → **Actions** → **General** → 拉到底 **Workflow permissions**
→ 选 **Read and write permissions** → **Save**

不设这个，编译出来也发不了 Release。

### 3. 首次编译

- **Actions** → 左边选 **Build Cudy TR3000 256MB Firmware** → **Run workflow** → 直接 Run
- **Actions** → 左边选 **Build DHCP U-Boot (mt7981)** → **Run workflow** → 直接 Run

两个可以并行跑，互不影响。

---

## 五、编译耗时预期

| 项目 | 首次 | 有 ccache 后 |
| --- | --- | --- |
| 固件 | 约 3~5 小时 | 约 40~90 分钟 |
| U-Boot | 约 8~15 分钟 | 同上 |

GitHub 免费 runner 是 2 核 7GB，编译固件基本贴着 6 小时上限。
如果经常超时，可以：

- 到 **Settings → Billing** 看 Actions 额度
- 或者改用 `openwrt-25.12` 的 tag（如 `v25.12.2`）而不是分支 tip，缓存命中更稳
- 或者本地编译（README 里有完整命令）

---

## 六、已验证的事实（本机实测）

| 验证项 | 结果 |
| --- | --- |
| `config/256m.config` 能选中目标设备 | ✅ `CONFIG_TARGET_mediatek_filogic_DEVICE_cudy_tr3000-256mb-v1=y` |
| Vantage 主题能编进 image | ✅ `CONFIG_PACKAGE_luci-theme-vantage=y`、`luci-app-vantage=y`、中文本地化 `=y` |
| Vantage 首启动自动设为默认主题 | ✅ 包内 `30_luci-theme-vantage` 会写 `luci.main.mediaurlbase` |
| DHCP U-Boot 能编出 | ✅ 已实机编译成功：`fip-...992100B` + `bl2-...242528B` |
| 固件完整编译 | ✅ 已实机编译成功（35 分钟，-j4）：`squashfs-sysupgrade.bin` 13MB + `initramfs-kernel.bin` 13MB |

固件实机编译产物（10.10.14.203，`~/build/immortalwrt/bin/targets/mediatek/filogic/`）：

```
immortalwrt-mediatek-filogic-cudy_tr3000-256mb-v1-squashfs-sysupgrade.bin   13M
  sha256 10e810a9ec64dd60c8d438881fd035e925d9c212c2c51adb7dcbb3245b7366fe
immortalwrt-mediatek-filogic-cudy_tr3000-256mb-v1-initramfs-kernel.bin      13M
  sha256 2b2e8250980c4baac5e28fcde5b89fbe6aecc4477fa2544b86a7d5769e9625a7
```

manifest 里已确认主题相关包全部进固件：

```
luci-theme-vantage - 1.2.3-r1
luci-app-vantage - 1.2.3-r1
luci-i18n-vantage-theme-zh-cn - 1.2.3-r1
luci-i18n-vantage-zh-cn - 1.2.3-r1
```

U-Boot 实机编译产物（10.10.14.203 上的真实结果）：

```
bl2-mt7981_cudy_tr3000-v1-256mb_2025_md5-c3c14a4704d66d26fd9236eb8b4c4fc8.bin
    242528 字节  md5 c3c14a4704d66d26fd9236eb8b4c4fc8
fip-mt7981_cudy_tr3000-v1-256mb_2025-Yuzhii-dhcpd-fixed-parts_md5-3312ea35dcbe1cd5d4cf69b210f08f17.bin
    992100 字节  md5 3312ea35dcbe1cd5d4cf69b210f08f17
```

---

## 七、踩坑记录（省得你再走一遍）

1. **Ubuntu 26.04 没有 `qemu-user-static` 包** → 用 `qemu-user-binfmt`，二进制在 `/usr/bin/qemu-aarch64`
2. **ATF 编译报 `>> Unable to find python`** → 装 `python-is-python3`（ATF 的 `makeconfig_post.mk` 硬查找 `which python`，不是 `python3`）
3. **设备名变了**：参考项目用 `cudy_tr3000-v1-256mb`，官方 25.12 改成了 **`cudy_tr3000-256mb-v1`**，照抄会 defconfig 失败
4. **25.12 默认 apk 不是 opkg**（`CONFIG_USE_APK=y`），和老教程不一样
5. **`libgtk-3-0` 在 26.04 已 t64 化**（装 Clash Verge 时遇到，与本项目无关，仅备忘）
6. **参考项目 `diy-part2.sh` 里 `s/ci-llvm=true/ci-llvm=false/` 在 25.12 上无效** —— 25.12 的写法是 `llvm.download-ci-llvm=true`
7. **`tools/llvm-bpf` 从源码编会卡死几小时**（llvm-project 21.1.6，4185 个 CMake 目标，6.9GB 内存机器上几乎走不动）。
   根因：`toolchain/Config.in:328` 的 `HAS_PREBUILT_LLVM_TOOLCHAIN` 判断 `[ -f llvm-bpf/.llvm-version ]`，
   源码树根目录没有这个文件 → 触发 `USE_LLVM_BUILD` 从源码编译。
   **解法**：workflow 里已加「🧠 预装 llvm-bpf」步骤，直接下载官方预编译包
   `https://downloads.immortalwrt.org/releases/25.12.2/targets/mediatek/filogic/llvm-bpf-21.1.6.Linux-x86_64.tar.zst`（49MB）
   解压到 `staging_dir/host/` 并在源码树根建软链 `llvm-bpf -> staging_dir/host/llvm-bpf`，
   `make defconfig` 后会出现 `CONFIG_HAS_PREBUILT_LLVM_TOOLCHAIN=y`，就不再编 LLVM。
8. **编译时不要设 `http_proxy` 环境变量**：本机 Clash 未启动时 7897 无监听，
   导致 `dl_github_archive.py` 报 `Failed to connect to github.com port 443 via 127.0.0.1`。
   直连 GitHub 反而正常（实测 200）。
