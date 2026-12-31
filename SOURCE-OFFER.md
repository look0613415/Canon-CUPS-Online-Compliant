源码获取说明（GPL / 自由软件履行方式）
======================================

本包分发的是自由软件与文档，按 GPL 等许可证要求，提供对应源码的获取方式。

一、本包自带的两个脚本（GPL-2.0-or-later）
------------------------------------------
  install.sh
  scripts/build-driver-from-source.sh

  这两个脚本的"源码"就是脚本文件本身（bash 脚本，无编译产物）。你可直接阅读、修改、
  再分发，条件是保留许可声明并以同等许可发布。它们不含任何 Canon 代码。

二、Canon 官方 PPD（185 个机型，GPL-2.0-or-later）
-------------------------------------------------
  PPD 是纯文本，文件本身即"可修改形式"，随包提供已满足 GPL 对源码的要求。
  对应上游发行位置：
    https://gdlp01.c-wss.com/gds/9/0100012819/01/cnijfilter2-source-6.90-1.tar.gz
  解包后位于 cnijfilter2-source-6.90-1/ppd/ 下。

三、Canon 被点名的自由软件模块（cmdtocanonij2/3、cnijbe2、lgmon3、
    rastertocanonij、tocanonij、tocnpwg —— 均为 GPL-2.0）
-------------------------------------------------------
  本包不分发这些模块的二进制，但如果你用 --vendor-src 在本机编译它们，
  其源码来自同一份官方 tarball：

    https://gdlp01.c-wss.com/gds/9/0100012819/01/cnijfilter2-source-6.90-1.tar.gz
    文件名: cnijfilter2-source-6.90-1.tar.gz（约 3.3 MB）

  也可用 install.sh --fetch-canon 直接下到 vendor/。

  书面要约：本包提供者承诺，自本包发布之日起三年内，任何收到本包的个人或组织，
  可书面索取上述 Canon 源码包的副本（我们将提供上述官方 URL 及校验值；
  若官方 URL 失效，协助从镜像获取）。索取方式：向交付本包给你的联系人提出即可。

四、发行版依赖（cups / cups-filters / ghostscript / avahi 等）
-------------------------------------------------------------
  本版不随包分发任何 .deb，因此不承担这些包的源码分发义务；它们由 apt 从发行版
  仓库获取，源码按 Debian/Ubuntu 规则在同仓库的 source 组件中：

    Ubuntu: http://archive.ubuntu.com/ubuntu/pool/   （arm64/armhf 用 ports.ubuntu.com）
    Debian: http://deb.debian.org/debian/pool/

  单包源码获取方式（在已装好 deb-src 源的机器上）:
    apt-get source cups
    apt-get source cups-filters

  批量做法（本机已装包的版本精确对应）:
    dpkg-query -W -f='${Package} ${Version} ${Source}\n' cups cups-filters \
      | while read p v s; do apt-get source "${s:-$p}" 2>/dev/null || true; done

  三年书面要约同样适用于本包提供者在发行版包基础上所做的任何修改（本包未做修改）。

五、Canon 专有部分
------------------
  com/libs_bin_*/libcnbp*.so、libcnnet2.so 等闭源库**不属于**自由软件，
  Canon EULA 未授权再分发，因此本包不提供、也不代取源码或二进制。
  获取渠道见 vendor/README.txt。
