#!/usr/bin/env bash
# =============================================================================
# build-driver-from-source.sh —— 用你自备的 Canon 源码在本机编出 cnijfilter2 deb
#
#   本脚本自身是 GPL-2.0+；它只是构建工具，不包含任何 Canon 代码或二进制。
#   输入: 你从佳能官网下载的 cnijfilter2-source-6.90-1.tar.gz（含 com/libs_bin_*）
#   输出: ./cnijfilter2-<arch>_6.90-1_<arch>.deb（本地生成，不随包分发）
#
#   用法:
#     bash build-driver-from-source.sh <源码.tar.gz> [--arch amd64|arm64] [--out DIR]
#
#   说明: --arch 留空时按 uname -m 自动判断；源码里没有对应架构的 libs_bin_*
#         目录时直接报错退出（Canon 只提供 x86_64 / i686 / aarch64 / mips64）。
# =============================================================================
set -euo pipefail

TARBALL=""
WANT_ARCH=""
OUT="."

while [ $# -gt 0 ]; do
  case "$1" in
    --arch) WANT_ARCH="${2:-}"; shift 2 ;;
    --out)  OUT="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) [ -z "$TARBALL" ] && TARBALL="$1" || { echo "多余参数: $1" >&2; exit 1; }; shift ;;
  esac
done

die() { printf "  \033[31m✗\033[0m %s\n" "$*" >&2; exit 1; }
ok()  { printf "  \033[32m✓\033[0m %s\n" "$*"; }
say() { printf "\n\033[36m=== %s ===\033[0m\n" "$*"; }

[ -n "$TARBALL" ] && [ -f "$TARBALL" ] || die "用法: bash $0 <cnijfilter2-source-6.90-1.tar.gz>"

M="$(uname -m)"
A="${WANT_ARCH:-}"
if [ -z "$A" ]; then
  case "$M" in
    x86_64|amd64) A=amd64 ;;
    aarch64|arm64) A=arm64 ;;
    armv7l|armv8l|armhf) die "armhf 没有 Canon 闭源库，编不出来（只能无驱打印）" ;;
    *) die "不支持的架构 $M" ;;
  esac
fi
case "$A" in
  amd64) CANLIB=x86_64;  LIBDIR=/usr/lib/x86_64-linux-gnu ;;
  arm64) CANLIB=aarch64; LIBDIR=/usr/lib/aarch64-linux-gnu ;;
  *) die "--arch 只支持 amd64 / arm64（armhf 无闭源库）" ;;
esac

command -v gcc >/dev/null || die "缺 gcc，先装编译工具链（install.sh --with-buildtools）"
command -v dpkg-deb >/dev/null || die "缺 dpkg-deb"

WORK="$(mktemp -d /tmp/canon-build-XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

say "1/6 解包源码"
tar -xzf "$TARBALL" -C "$WORK"
SDIR="$(find "$WORK" -maxdepth 2 -type d -name 'cnijfilter2-source-*' | head -1)"
[ -n "$SDIR" ] || die "tarball 里找不到 cnijfilter2-source-* 目录"
[ -d "$SDIR/com/libs_bin_$CANLIB" ] || die "源码里没有 com/libs_bin_$CANLIB，该版本不支持 $A"
ok "源码就绪（$CANLIB 闭源库 $(ls "$SDIR/com/libs_bin_$CANLIB" | wc -l) 个）"

say "2/6 上游补丁（GET_PROTOCOL 声明冲突）"
sed -e '/GET_PROTOCOL/ s:^int:extern &:g' -i "$SDIR/lgmon3/src/cnijlgmon3.c"
ok "已打补丁"

say "3/6 编译模块"
MODULES=(cmdtocanonij2 cmdtocanonij3 cnijbe2 lgmon3 rastertocanonij tocanonij tocnpwg)
mkdir -p "$WORK/logs"
for d in "${MODULES[@]}"; do
  printf "  [%s] " "$d"
  if ( cd "$SDIR/$d" && \
       ./autogen.sh --prefix=/usr \
         --enable-libpath="$LIBDIR/bjlib2" \
         --enable-progpath=/usr/bin \
         --datadir=/usr/share \
         LDFLAGS="-L../../com/libs_bin_$CANLIB" > "$WORK/logs/$d.cfg.log" 2>&1 && \
       make -j"$(nproc)" > "$WORK/logs/$d.make.log" 2>&1 ); then
    echo OK
  else
    echo FAIL
    tail -n 12 "$WORK/logs/$d.make.log" 2>/dev/null | sed 's/^/      /'
    tail -n 6 "$WORK/logs/$d.cfg.log" 2>/dev/null | sed 's/^/      /'
    die "$d 编译失败"
  fi
done
ok "全部编译通过"

say "4/6 组装 deb 目录树"
ST="$WORK/pkg"
rm -rf "$ST"
mkdir -p "$ST"/{DEBIAN,usr/lib/cups/filter,usr/lib/cups/backend,usr/bin,usr/share/cups/model}
mkdir -p "$ST$LIBDIR" "$ST$LIBDIR/bjlib2"
for d in "${MODULES[@]}"; do
  ( cd "$SDIR/$d" && make install DESTDIR="$ST" > "$WORK/logs/$d.install.log" 2>&1 ) || {
    tail -n 10 "$WORK/logs/$d.install.log" | sed 's/^/      /'
    die "$d 安装到 staging 失败"
  }
done
# 闭源库与 ini（从你自备的源码里取）
install -m755 "$SDIR"/com/libs_bin_"$CANLIB"/*.so.* "$ST$LIBDIR"/
for base in libcnbpcnclapicom2 libcnbpnet20 libcnbpnet30 libcnnet2; do
  real="$(ls "$ST$LIBDIR"/$base.so.* 2>/dev/null | head -1)"
  [ -n "$real" ] && ln -sf "$(basename "$real")" "$ST$LIBDIR/$base.so"
done
mkdir -p "$ST$LIBDIR/bjlib2"
install -m644 "$SDIR/com/ini/cnnet.ini" "$ST$LIBDIR/bjlib2/cnnet.ini"
ok "文件就绪"

say "5/6 生成控制文件"
cat > "$ST/DEBIAN/control" <<CTL
Package: cnijfilter2-${A}
Version: 6.90-1
Section: utils
Priority: optional
Architecture: ${A}
Maintainer: local build (user-supplied source)
Description: Canon IJ Printer Driver (cnijfilter2 6.90) for ${A}
 Built locally from Canon source supplied by the user.
 Contains Canon proprietary binary modules (com/libs_bin_${CANLIB}); do not redistribute.
CTL
cat > "$ST/DEBIAN/postinst" <<'POST'
#!/bin/sh
set -e
ldconfig 2>/dev/null || true
chmod 755 /usr/lib/cups/filter/cmdtocanonij2 /usr/lib/cups/filter/cmdtocanonij3 \
         /usr/lib/cups/filter/rastertocanonij /usr/lib/cups/backend/cnijbe2 2>/dev/null || true
exit 0
POST
chmod 755 "$ST/DEBIAN/postinst"
ok "control/postinst 写好"

say "6/6 打包"
mkdir -p "$OUT"
DEB="$OUT/cnijfilter2-${A}_6.90-1_${A}.deb"
dpkg-deb -b "$ST" "$DEB" >/dev/null 2>&1 || die "dpkg-deb 打包失败"
ok "产出: $DEB ($(du -h "$DEB" | cut -f1))"
echo
echo "下一步: sudo bash install.sh --vendor-deb \"$DEB\" --accept-canon-license"
echo "注意: 这个 deb 含 Canon 专有库，仅限你自己使用，不要分发。"
