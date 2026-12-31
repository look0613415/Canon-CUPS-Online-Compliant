# 许可合规说明 —— Canon CUPS 在线三合一合规版

本文件说明包内每个组件为什么在包里、哪些被剔除、依据是什么。判定标准只有一条：
**Canon 的 EULA 是否允许再分发该文件**；与它是不是"免费的"无关。

## 1. 逐组件判定

| 组件 | 是否随包分发 | 许可 / 依据 |
|---|---|---|
| `install.sh`、`scripts/build-driver-from-source.sh` | 是 | 本项目原创，GPL-2.0-or-later |
| `ppd/*.ppd`、`ppd/all/*.ppd`（185 个机型） | 是 | 文件头写明 `Copyright CANON INC. 2001-2019` 且 `GPL-2.0-or-later`，GPL 允许再分发 |
| `LICENSES/` 14 份全文 | 是 | 各许可证原文，本身可自由分发 |
| `README.txt` / `COMPLIANCE.md` / `SOURCE-OFFER.txt` | 是 | 原创文档 |
| Canon 专有库 `libcnbpcnclapicom2.so.5.0.0`、`libcnbpnet20.so.1.0.0`、`libcnbpnet30.so.1.0.0`、`libcnnet2.so.1.2.5`（4 架构共 16 个） | **否** | EULA 第 2 条(1) 禁止 rent/lease/sublicense/loan/**sell/assign/convey/transfer**；第 7 条只放行被 NOTICE 点名的自由软件模块 |
| 我们预编译的 `cnijfilter2` deb（含上述库） | **否** | 同上，含专有库即不可分发 |
| Canon 官方源码 tarball `cnijfilter2-source-6.90-1.tar.gz` | **否** | 源码包内含 `com/libs_bin_*` 闭源二进制，整体随包分发等同分发专有库 |
| 1594 个 CUPS 依赖 deb（离线版里的 `debs/`） | **否（本版不带）** | 它们在发行版仓库里本来就能自由获取；本版改为 apt 现取，因此也不需要附 12 MB 第三方版权汇总 |

判定依据原文（Canon 源码包 `doc/LICENSE-cnijfilter-6.90EN.txt`）：

- 第 1 条：Canon 保留软件及其副本的一切权利、所有权和利益。
- 第 2 条(1)：*"You shall not rent, lease, sublicense, loan, sell, assign, convey, and transfer the Software."*
- 第 7 条：*"Some software modules ... are free software ... you may redistribute them and/or modify them under the terms of NOTICE and GPL."*

各模块自身许可（源码包内）：

| 模块 | 许可 | 备注 |
|---|---|---|
| `cmdtocanonij2`、`cmdtocanonij3` | GPL-2.0 | `cmdtocanonij3/LICENSE` 带 EXCEPTION，允许链接 Canon binary modules |
| `cnijbe2` | GPL-2.0（`LICENSE.canon.txt` 一句声明 + `LICENSE.txt` 42 KB CUPS 许可） | backend |
| `lgmon3` | GPL-2.0（`LICENSE.canon.txt`） | 墨量查询 |
| `rastertocanonij`、`tocanonij`、`tocnpwg` | GPL-2.0 | filter |

`cmdtocanonij3` 的 EXCEPTION 反向印证了那 4 个 `.so` 不是 GPL 产物——否则不需要专门开例外允许链接。

## 2. 我们如何履约

1. **不持有、不再分发专有二进制。** 包内无 `.so`、无 deb、无源码 tarball，`vendor/` 是空槽。
2. **把获取责任交还给你。** `vendor/README.txt` 给出佳能官网入口；`--fetch-canon` 是
   帮你从佳能官网下载到你自己的机器，不经过本包、不进入本包。
3. **GPL 义务。** 我们分发的 PPD 与被点名的 GPL 模块，其源码获取方式见 `SOURCE-OFFER.txt`
   （Canon 官方源码 URL + 三年书面要约）。
4. **许可门槛。** `install.sh` 在检测到 `vendor/` 里有 Canon 文件而命令行没带
   `--accept-canon-license` 时，于第 3/7 步直接拒绝退出，确保使用者明确知晓 EULA。
5. **编译产物带警示。** `build-driver-from-source.sh` 生成的 deb 在 `Description`
   里写明含 `com/libs_bin_*` 专有模块、不得再分发，脚本结尾也再提示一次。

## 3. 第三方组件

本版不分发发行版 deb，因此不附 `THIRD-PARTY-COPYRIGHTS.txt`。apt 安装后每个包的
版权与许可位于 `/usr/share/doc/<包名>/copyright`，可随时查阅：

    dpkg -L cups | grep copyright
    zcat /usr/share/doc/cups/copyright | head -40

`LICENSES/` 里的 14 份全文是给 PPD 与脚本可能涉及的许可证提供本地副本，便于离线核对。

## 4. 边界声明

本包不构成法律意见。若你要对外分发**你自己编译**的 cnijfilter2 deb，或把本包放进
企业镜像/产品里，请先让法务看过 Canon EULA；按现有文本，那一步是没有授权基础的。
