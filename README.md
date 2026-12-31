# Canon CUPS Online Compliant

Canon PIXMA / MAXIFY 系列喷墨打印机在 Ubuntu / Debian 上的 CUPS 安装包 —— **在线三合一 · 许可合规版**。

支持 `amd64` / `arm64` / `armhf`；按需联网从发行版仓库取依赖，仓库本身**不含任何 Canon 专有二进制**。

```
2.1 MB 压缩包  ·  207 个文件  ·  185 个机型 PPD  ·  三种驱动模式
```

## 为什么有这个仓库

Canon 官方的 `cnijfilter2` 把 4 个闭源库（`libcnbpcnclapicom2` / `libcnbpnet20` / `libcnbpnet30` / `libcnnet2`）塞在源码包里，EULA 第 2 条(1) 明文禁止 `rent, lease, sublicense, loan, sell, assign, convey, and transfer`。所以任何把驱动 deb 打包分发的做法都存在授权问题 —— 网上流传的"Canon 驱动离线包"大多踩在这一条上。

这个仓库的取舍是：

- **分发的**：Canon 自己以 GPL-2.0-or-later 发布的 185 个 PPD、本项目脚本（GPL-2.0+）、许可证全文。
- **不分发的**：那 4 个闭源 `.so`、预编译驱动 deb、Canon 源码 tarball。由使用者从佳能官网自取，放进 `vendor/`。
- **可选的**：`--fetch-canon` 帮你从佳能官网下载到你自己机器上（不经过本仓库）。

细节和条款原文引用见 [COMPLIANCE.md](COMPLIANCE.md)。

## 三种模式

| 模式 | 用什么 | 命令 |
|---|---|---|
| **A. 无驱**（默认） | IPP / AirPrint，不用任何 Canon 文件 | `sudo bash install.sh -i 192.168.1.50 -M G5080` |
| **B. 你的官方 deb** | 你从佳能官网下的 deb | `sudo bash install.sh --vendor-deb vendor/xxx.deb --accept-canon-license -i 192.168.1.50` |
| **C. 源码本地编译** | 你自备的源码 tarball，本机编出 deb | `sudo bash install.sh --fetch-canon --vendor-src vendor/cnijfilter2-source-6.90-1.tar.gz --accept-canon-license -i 192.168.1.50` |

模式 B/C 必须带 `--accept-canon-license`（表示你已从佳能官方取得文件并接受其 EULA）。不带的话脚本在 3/7 步直接拒绝退出。

## 快速开始

```bash
curl -L -o canon.tar.gz https://github.com/look0613415/Canon-CUPS-Online-Compliant/archive/refs/heads/main.tar.gz
tar -xzf canon.tar.gz && cd Canon-CUPS-Online-Compliant-main
sudo bash install.sh -i 192.168.1.50 -M G5080        # 先试无驱
```

装完验证：

```bash
lpstat -p -d
echo test | lp -d G5080
```

## 为什么在线版只有 2 MB

离线版要带 1594 个 CUPS 依赖 deb（732 MB）。这些包本来就在发行版仓库里，online 版改为 apt 现取，顺带也不需要附 12 MB 的第三方版权汇总 —— 不分发 deb 就没有这项义务。

## arm64 / 国内网络

arm64、armhf 的 Ubuntu 包走 `ports.ubuntu.com`，国内直连很慢。一条命令换源：

```bash
sudo bash install.sh --mirror ustc -i 192.168.1.50 -M G5080
# 可选 ustc | aliyun | tuna | official | 自填 URL
sudo bash install.sh --restore-sources     # 一键还原（原配置备份在 /etc/apt/sources.list.aiops-bak）
```

armhf 没有 Canon 闭源库，脚本会自动降级为无驱模式 —— 这是硬限制，不是 bug。

## 目录结构

```
install.sh                        安装主脚本
scripts/build-driver-from-source.sh   把 Canon 源码在本机编成 deb
ppd/                              默认 2 个 G 系列 PPD
ppd/all/                          183 个机型 PPD（共 185）
LICENSES/                         14 份许可证全文
vendor/                           空槽，放你自备的 Canon 文件
COMPLIANCE.md                     逐组件许可判定 + EULA 原文引用
SOURCE-OFFER.md                   GPL 源码获取方式
THIRD-PARTY-COPYRIGHTS.md         依赖许可说明
SHA256SUMS                        全量校验和
```

## 已在真机环境验证

在 Ubuntu 20.04 arm64 容器上实测：

- 无驱模式：`driverless` / `everywhere` / `ipp backend` 三项自检通过
- 模式 B：回环打印抓到 28318 字节 `IXVEC`（佳能原生格式）
- 模式 C：源码下载 → 7 模块编译 → 打包 → 安装 → 回环 28278 字节 `IXVEC`
- 换源 + 还原：`--mirror ustc` 后 `apt-get update` 通过，`--restore-sources` 还原成功

回环验证不需要真打印机：脚本起一个本地 socket 监听，用你指定的 PPD 建临时队列，发一张测试页，检查抓到的数据是不是佳能的 `IXVEC` 流。

## 许可

- 本仓库脚本与文档：**GPL-2.0-or-later**（见 [LICENSE](LICENSE)）
- `ppd/` 下的 PPD：Canon 发布的 **GPL-2.0-or-later**
- Canon 专有部分：**不在本仓库**，见 [COMPLIANCE.md](COMPLIANCE.md)

## 免责

不是佳能官方项目。Canon、PIXMA、MAXIFY 是其各自所有者的商标。使用本仓库的脚本前请自行核对你的打印机型号与佳能 EULA。

## 国内网络提示

`raw.githubusercontent.com` 和 `codeload.github.com` 在国内经常超时。如果你的 `curl` 拉不下来归档，可以：

- 用任意 GitHub 镜像前缀访问 `https://github.com/look0613415/Canon-CUPS-Online-Compliant`（例如把归档 URL 前面加代理域名）
- 或者直接下本地发布包（2.1 MB 的 `Canon-CUPS-Online-Compliant.tar.gz`），内容与仓库一致
- 只取脚本时也可以逐个点开文件用 "Raw / Download" 按钮

装好之后的 `--mirror ustc` 换源逻辑与本仓库能否访问无关。
## 直接下载（推荐）

不想 clone 就下 Release 资产：

- [Canon-CUPS-Online-Compliant.tar.gz](https://github.com/look0613415/Canon-CUPS-Online-Compliant/releases/download/v1.0.0/Canon-CUPS-Online-Compliant.tar.gz) — 2.1 MB，解包即用
- [install.sh](https://github.com/look0613415/Canon-CUPS-Online-Compliant/releases/download/v1.0.0/install.sh) — 20 KB，只想取脚本时用

校验：

```bash
sha256sum Canon-CUPS-Online-Compliant.tar.gz
# 应为 a064417177cfc40699483856726884c554fa39c7f9e216378e11fd853a8c6169
```