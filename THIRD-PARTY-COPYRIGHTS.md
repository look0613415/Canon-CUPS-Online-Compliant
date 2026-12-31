第三方组件版权说明（在线版）
============================

本包（在线合规版）**不分发任何发行版 .deb 文件**，因此不附逐包版权汇总。
依赖由 apt 在安装时从发行版仓库获取，其版权与许可证随包一起落在：

    /usr/share/doc/<包名>/copyright
    /usr/share/doc/<包名>/changelog.Debian.gz

自查方式：

    dpkg -L cups-filters | grep /usr/share/doc
    zcat /usr/share/doc/cups-filters/copyright | head -60

本机已装包的许可家族快速统计：

    for p in $(dpkg-query -W -f='${Package}\n' cups cups-client cups-filters cups-bsd ghostscript); do
      printf '%-16s ' "$p"
      zcat "/usr/share/doc/$p/copyright" 2>/dev/null \
        | grep -m1 -iE '^(License|License:)' || echo '(见 copyright 全文)'
    done

典型依赖及其主要许可：

    cups / cups-filters       Apache-2.0 + GPL-2.0 + LGPL-2.1（混合，见各自 copyright）
    ghostscript               AGPL-3.0（cups-filters 可选依赖，本文本包不含其二进制）
    libcups2 / libcupsimage2  Apache-2.0 + LGPL-2.1
    avahi-daemon              LGPL-2.1
    build-essential 及其依赖   GPL 系（gcc、binutils、make、dpkg-dev 等）

本包自带的自由软件资产（PPD、LICENSES、脚本）的许可与源码获取见 SOURCE-OFFER.txt
与 COMPLIANCE.md。

若你把本包与离线版的 deb 目录一起分发（例如合并两个包），请一并附上离线版里的
THIRD-PARTY-COPYRIGHTS.txt（12 MB，1260 个唯一包逐条），那是分发 deb 时的义务。
