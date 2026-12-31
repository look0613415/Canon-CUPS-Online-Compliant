vendor/ —— 放你自己从佳能官网取的 Canon 驱动文件
=================================================

这个目录默认是空的。本包不含 Canon 专有二进制（原因见 ../COMPLIANCE.md），
Canon 驱动要你自己从官方渠道下，然后放到这里，install.sh 会自动识别。

本目录内容只供你自己的设备使用，不要再分发给别人。


一、需要什么（三选一）
----------------------
  A. 现成 deb（最省事，amd64 / arm64 都有）
     文件名类似: cnijfilter2_<版本>-1_<架构>.deb
     放置: 直接丢进 vendor/，例如 vendor/cnijfilter2_6.90-1_amd64.deb
     用法: sudo bash install.sh --vendor-deb vendor/cnijfilter2_6.90-1_amd64.deb --accept-canon-license

  B. 源码 tarball（想自己编）
     install.sh 可以帮你从佳能官网下（只下到你本机，不进包）:
       sudo bash install.sh --fetch-canon --vendor-src vendor/cnijfilter2-source-6.90-1.tar.gz --accept-canon-license
     工具链会按需 apt 装，不用手动 --with-buildtools。

  C. 什么都不放 → install.sh 自动走 IPP/AirPrint 无驱打印（前提打印机支持 AirPrint）
     armhf 只能走这条（Canon 没有 32 位 ARM 库）。


二、官方下载入口
----------------
  佳能全球下载站: https://global.canon/en/support/
  进「Support」→ 选你的机型（如 PIXMA G5080）→ 选操作系统 "Linux" →
  下 "IJ Printer Driver (cnijfilter2)" 的 Debian 包，该页 Source Code 区有源码 tarball。

  直连地址（6.90 版源码，实测可下）:
  https://gdlp01.c-wss.com/gds/9/0100012819/01/cnijfilter2-source-6.90-1.tar.gz

  注意: Canon 只提供 x86_64 / i686 / aarch64 / mips64 四种库，没有 32 位 ARM（armhf）。


三、放好之后
------------
  原厂驱动 + 建队列:
    sudo bash install.sh --vendor-deb vendor/cnijfilter2_6.90-1_amd64.deb \
                         --accept-canon-license -i 192.168.1.50 -M G5080

  只验链路（不建队列）:
    sudo bash install.sh --vendor-deb vendor/xxx.deb --accept-canon-license --verify-only -M G6080

  --accept-canon-license 是必须的：它表示「你已从佳能官方取得该软件并接受其 EULA」。
  不带这个参数，脚本拒绝使用 vendor/ 里的任何 Canon 文件。


四、装完的持久化
----------------
  install.sh 会把用到的驱动 deb 备份到 /etc/cups/canon-drv，PPD 备份到 /etc/cups/canon-ppd，
  并生成 /etc/cups/canon-ppd/restore.sh。容器/系统重建后跑一次即可恢复，不用重新取文件。
