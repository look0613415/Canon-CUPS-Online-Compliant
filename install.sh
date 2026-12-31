#!/usr/bin/env bash
# =============================================================================
# install.sh —— Canon 喷墨打印机 CUPS 安装包【在线 + 许可合规 版】
#
#   和「离线合规版」的区别：包内不含 1594 个 CUPS 依赖 deb，也不含任何 Canon
#   专有二进制/源码。依赖在安装时用 apt 从发行版仓库现取（需要联网）。
#   包内只带自由软件资产:
#     ppd/ + ppd/all/      Canon 官方 GPL-2.0+ PPD（185 个机型）
#     LICENSES/            许可证全文（GPL/LGPL/Apache/MPL/BSD...）
#     scripts/build-driver-from-source.sh   在你机器上把 Canon 源码编成 deb
#     vendor/             放你自备的 Canon 文件（空槽）
#
#   用法:
#     sudo bash install.sh                                 # 自动选模式
#     sudo bash install.sh -i 192.168.1.50 -M G5080        # 建队列并设默认
#     sudo bash install.sh --fetch-canon --vendor-src ...  # 先下官方源码再本地编译
#     sudo bash install.sh --vendor-deb vendor/cnijfilter2_xxx_amd64.deb --accept-canon-license
#     sudo bash install.sh --vendor-src vendor/cnijfilter2-source-6.90-1.tar.gz --accept-canon-license
#     sudo bash install.sh --driverless                    # 强制 IPP/AirPrint 无驱
#     sudo bash install.sh --with-buildtools               # 顺带 apt 装编译工具链
#     sudo bash install.sh --mirror ustc                   # 换镜像源(ustc|aliyun|tuna|official)
#     sudo bash install.sh --restore-sources               # 还原换源前的 apt 配置
#     sudo bash install.sh --verify-only -M G6080          # 只验链路
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
CNIJ_VER="6.90"
CANON_SRC_URL="https://gdlp01.c-wss.com/gds/9/0100012819/01/cnijfilter2-source-6.90-1.tar.gz"
CANON_SRC_NAME="cnijfilter2-source-6.90-1.tar.gz"
PRINTER_IP=""
QUEUE_NAME=""
MODEL="G5080"
VERIFY_ONLY=0
DO_TEST=1
WITH_BUILD=0
ALL_PPD=0
VENDOR_DEB=""
VENDOR_SRC=""
FORCE_DRIVERLESS=0
ACCEPT_CANON=0
FETCH_CANON=0
MIRROR=""
RESTORE_SOURCES=0
APT_UPDATED=0

C_G=$'\033[32m'; C_Y=$'\033[33m'; C_R=$'\033[31m'; C_B=$'\033[36m'; C_0=$'\033[0m'
[ -t 1 ] || { C_G=""; C_Y=""; C_R=""; C_B=""; C_0=""; }
step() { printf "\n${C_B}=== %s ===${C_0}\n" "$*"; }
ok()   { printf "  ${C_G}✓${C_0} %s\n" "$*"; }
warn() { printf "  ${C_Y}!${C_0} %s\n" "$*"; }
die()  { printf "  ${C_R}✗ %s${C_0}\n" "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    -i|--printer-ip)        PRINTER_IP="${2:-}"; shift 2 ;;
    -M|--model)             MODEL="${2:-}";      shift 2 ;;
    -q|--queue)             QUEUE_NAME="${2:-}"; shift 2 ;;
    --vendor-deb)           VENDOR_DEB="${2:-}"; shift 2 ;;
    --vendor-src)           VENDOR_SRC="${2:-}"; shift 2 ;;
    --mirror)               MIRROR="${2:-}";     shift 2 ;;
    --fetch-canon)          FETCH_CANON=1; shift ;;
    --restore-sources)      RESTORE_SOURCES=1; shift ;;
    --driverless)           FORCE_DRIVERLESS=1; shift ;;
    --accept-canon-license) ACCEPT_CANON=1; shift ;;
    --with-buildtools)      WITH_BUILD=1; shift ;;
    --all-ppd)              ALL_PPD=1; shift ;;
    --verify-only)          VERIFY_ONLY=1; shift ;;
    --no-test)              DO_TEST=0; shift ;;
    -h|--help)              sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "未知参数: $1（用 -h 看用法）" ;;
  esac
done

# ---------------------------- apt 基础设施 ------------------------------------
APT_BAK=/etc/apt/sources.list.aiops-bak

restore_sources() {
  step "还原 apt 源配置"
  if [ -f "$APT_BAK" ]; then cp -f "$APT_BAK" /etc/apt/sources.list; ok "已还原 /etc/apt/sources.list"; else warn "没有备份文件，跳过"; fi
  local f
  for f in /etc/apt/sources.list.d/*.aiops-disabled; do
    [ -f "$f" ] || continue
    mv -f "$f" "${f%.aiops-disabled}"; ok "恢复 $(basename "${f%.aiops-disabled}")"
  done
  apt-get update -qq 2>/dev/null || true
}

set_mirror() {
  local want="$1" base comps
  case "$want" in
    ustc)     base="https://mirrors.ustc.edu.cn" ;;
    aliyun)   base="https://mirrors.aliyun.com" ;;
    tuna)     base="https://mirrors.tuna.tsinghua.edu.cn" ;;
    official) base="" ;;
    http*|ftp*) base="${want%%/ubuntu*}" ;;
    *) die "--mirror 只接受 ustc|aliyun|tuna|official 或完整 URL（如 https://mirrors.ustc.edu.cn）" ;;
  esac
  comps="main restricted universe multiverse"
  [ -f "$APT_BAK" ] || cp -f /etc/apt/sources.list "$APT_BAK" 2>/dev/null || true

  local is_ports=0
  case "$DEB_ARCH" in arm64|armhf) is_ports=1 ;; esac
  [ -d /etc/apt/sources.list.d ] && for f in /etc/apt/sources.list.d/*.sources; do
    [ -f "$f" ] && mv -f "$f" "$f.aiops-disabled"
  done

  if [ "$OS_ID" = "debian" ]; then
    {
      echo "deb ${base:-http://deb.debian.org}/debian ${CODENAME} ${comps}"
      echo "deb ${base:-http://deb.debian.org}/debian ${CODENAME}-updates ${comps}"
      echo "deb ${base:-http://security.debian.org}/debian-security ${CODENAME}-security ${comps}"
    } > /etc/apt/sources.list
  else
    local root="$base/ubuntu"; [ "$is_ports" -eq 1 ] && root="$base/ubuntu-ports"
    [ -n "$base" ] || { [ "$is_ports" -eq 1 ] && root="http://ports.ubuntu.com/ubuntu-ports" || root="http://archive.ubuntu.com/ubuntu"; }
    printf 'deb %s %s %s\ndeb %s %s-updates %s\ndeb %s %s-security %s\n' \
      "$root" "$CODENAME" "$comps" "$root" "$CODENAME" "$comps" "$root" "$CODENAME" "$comps" > /etc/apt/sources.list
  fi
  ok "已换源 -> $(head -1 /etc/apt/sources.list | awk '{print $2}')（原配置备份在 $APT_BAK）"
  APT_UPDATED=0
}

apt_update_once() {
  [ "$APT_UPDATED" -eq 1 ] && return 0
  printf "  apt-get update ... "
  if apt-get update -qq >/tmp/canon-apt.log 2>&1; then echo "OK"; APT_UPDATED=1; return 0; fi
  echo "失败"
  tail -n 12 /tmp/canon-apt.log | sed 's/^/    /'
  die "apt 源不可用。可试: bash install.sh --mirror ustc（已改过的源用 --restore-sources 还原）"
}

apt_install() {
  apt_update_once
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@" >/tmp/canon-apt.log 2>&1 \
    || { tail -n 20 /tmp/canon-apt.log | sed 's/^/    /'; die "apt 安装失败: $*（日志 /tmp/canon-apt.log，可 --mirror ustc 换源重试）"; }
}

# ---------------------------- 0. 环境自检 -------------------------------------
check_env() {
  step "0/7 环境自检"
  [ "$(id -u)" -eq 0 ] || die "必须用 root 运行（sudo bash install.sh）"
  if [ "$RESTORE_SOURCES" -eq 1 ]; then restore_sources; exit 0; fi

  ARCH="$(uname -m)"
  case "$ARCH" in
    aarch64|arm64) DEB_ARCH=arm64; CANON_LIBARCH=aarch64; LIBDIR=/usr/lib/aarch64-linux-gnu ;;
    x86_64|amd64)  DEB_ARCH=amd64; CANON_LIBARCH=x86_64;  LIBDIR=/usr/lib/x86_64-linux-gnu ;;
    armv7l|armv8l|armhf) DEB_ARCH=armhf; CANON_LIBARCH=""; LIBDIR=/usr/lib/arm-linux-gnueabihf ;;
    *) die "支持 amd64 / arm64 / armhf，当前 $ARCH 不支持" ;;
  esac
  ok "架构 $ARCH -> $DEB_ARCH"

  OS_ID="$(. /etc/os-release 2>/dev/null && echo "${ID:-unknown}")"
  CODENAME="$(. /etc/os-release 2>/dev/null && echo "${VERSION_CODENAME:-}")"
  [ -n "$CODENAME" ] || CODENAME="$(lsb_release -sc 2>/dev/null || true)"
  command -v apt-get >/dev/null || die "本脚本按 Debian/Ubuntu 的 apt 设计，当前系统无 apt-get"
  [ -n "$CODENAME" ] && ok "系统 $OS_ID $CODENAME" || warn "取不到 codename，换源需手动"
}

# ---------------------------- 1. 校验 -----------------------------------------
verify_bundle() {
  step "1/7 校验包完整性"
  if [ -f "$HERE/SHA256SUMS" ] && command -v sha256sum >/dev/null; then
    local bad
    # LC_ALL=C 是必须的：中文/日文 locale 下 sha256sum 把 "OK" 输出成本地化文字（如「成功」）
    bad="$(cd "$HERE" && LC_ALL=C sha256sum -c --ignore-missing SHA256SUMS 2>/dev/null \
           | LC_ALL=C grep -vc ': OK$' || true)"
    if [ "${bad:-0}" -gt 0 ]; then warn "$bad 个文件校验异常（拷贝不完整？）"; else ok "全部文件校验通过"; fi
  else
    warn "缺 SHA256SUMS 或 sha256sum，跳过"
  fi
}

# ---------------------------- 2. 在线装 CUPS ----------------------------------
install_cups() {
  step "2/7 在线安装 CUPS 及运行依赖"
  [ -n "$MIRROR" ] && set_mirror "$MIRROR"
  if command -v cupsd >/dev/null && command -v lpadmin >/dev/null; then
    ok "系统已有 CUPS，跳过"
  else
    ok "从发行版仓库取: cups cups-client cups-filters"
    apt_install cups cups-client cups-filters
    [ -x /usr/lib/cups/backend/ipp ] || apt_install cups-filters
    command -v cupsd >/dev/null || die "CUPS 装上了但找不到 cupsd，看 /tmp/canon-apt.log"
    ok "CUPS 已安装"
  fi
  # AirPrint 发现（可选，缺 avahi 只是搜不到，不影响 ipp:// 直连）
  if ! command -v avahi-daemon >/dev/null && ! systemctl is-active --quiet avahi-daemon 2>/dev/null; then
    warn "无 avahi-daemon（AirPrint 自动发现用；直连 ipp:// 不影响）"
  fi
}

ensure_cupsd_running() {
  local i
  for i in 1 2 3 4 5; do
    if LC_ALL=C LANG=C lpstat -r 2>/dev/null | grep -q running; then ok "cupsd 运行中"; return; fi
    sleep 2
  done
  warn "cupsd 未运行。systemd: systemctl enable --now cups；容器: 由 supervisord 托管"
}

# ---------------------------- 3. 驱动模式 -------------------------------------
fetch_canon_source() {
  [ "$FETCH_CANON" -eq 1 ] || return 0
  step "取 Canon 官方源码（你自己下载，包内不含）"
  local out="$HERE/vendor/$CANON_SRC_NAME"
  if [ -s "$out" ]; then ok "已有 $(basename "$out")，跳过下载"; VENDOR_SRC="$out"; return; fi
  mkdir -p "$HERE/vendor"
  if command -v curl >/dev/null; then
    curl -fL --retry 2 -m 900 -o "$out" "$CANON_SRC_URL" || die "下载失败，手动下: $CANON_SRC_URL"
  elif command -v wget >/dev/null; then
    wget -O "$out" "$CANON_SRC_URL" || die "下载失败，手动下: $CANON_SRC_URL"
  else
    die "没有 curl/wget，手动下载放到 vendor/: $CANON_SRC_URL"
  fi
  ok "已下载 $(du -h "$out" | cut -f1) -> vendor/$CANON_SRC_NAME"
  VENDOR_SRC="$out"
}

detect_mode() {
  step "3/7 驱动来源与许可判定"
  if [ "$DEB_ARCH" = "armhf" ]; then
    MODE=driverless; warn "armhf: Canon 无 32 位 ARM 闭源库，只能无驱打印"; return
  fi
  if [ "$FORCE_DRIVERLESS" -eq 1 ]; then MODE=driverless; ok "--driverless 指定"; return; fi

  [ -n "$VENDOR_DEB" ] || VENDOR_DEB="$(ls "$HERE"/vendor/cnijfilter2*.deb 2>/dev/null | head -1 || true)"
  [ -n "$VENDOR_SRC" ] || VENDOR_SRC="$(ls "$HERE"/vendor/cnijfilter2-source-*.tar.gz 2>/dev/null | head -1 || true)"

  if [ -n "$VENDOR_DEB" ] && [ -f "$VENDOR_DEB" ]; then
    MODE=vendor_deb
    [ "$ACCEPT_CANON" -eq 1 ] || die "使用 Canon 驱动前请确认你已从佳能官网取得该包并接受其 EULA: 追加 --accept-canon-license"
    ok "将安装你自备的 Canon deb: $(basename "$VENDOR_DEB")"
  elif [ -n "$VENDOR_SRC" ] && [ -f "$VENDOR_SRC" ]; then
    MODE=vendor_src
    [ "$ACCEPT_CANON" -eq 1 ] || die "本地编译 Canon 驱动前请确认已取得源码并接受其 EULA: 追加 --accept-canon-license"
    ok "将用你自备的 Canon 源码本地编译: $(basename "$VENDOR_SRC")"
  else
    MODE=driverless
    warn "vendor/ 里没有 Canon 驱动/源码 → 本机走 IPP/AirPrint 无驱打印"
    warn "要原厂驱动: --fetch-canon + --vendor-src，或把官方文件放进 vendor/ 后重跑"
  fi
}

# ---------------------------- 4. 驱动 -----------------------------------------
install_driver() {
  if [ "$MODE" = "driverless" ]; then
    step "4/7 无驱打印组件检查"
    command -v driverless >/dev/null && ok "driverless 就绪（cups-filters）" || { apt_install cups-filters && ok "已补装 cups-filters"; }
    LC_ALL=C lpinfo -m 2>/dev/null | grep -qi 'everywhere' && ok "everywhere 无驱模型可用" || warn "无 everywhere，将用 driverless 生成 PPD"
    warn "前提: 打印机自身支持 AirPrint/IPP Everywhere"
    return 0
  fi

  if [ "$MODE" = "vendor_src" ]; then
    step "4/7 本地编译 Canon 驱动（源码来自你自备的 tarball）"
    if ! command -v gcc >/dev/null || [ ! -f /usr/include/cups/cups.h ]; then
      warn "缺 gcc / libcups 头文件，先 apt 装编译工具链"
      apt_install build-essential dpkg-dev autoconf automake libtool pkg-config libcups2-dev libcupsimage2-dev
    fi
    bash "$HERE/scripts/build-driver-from-source.sh" "$VENDOR_SRC" --arch "$DEB_ARCH" --out "$HERE/vendor" \
      || die "编译失败，见上面的日志"
    VENDOR_DEB="$(ls "$HERE"/vendor/cnijfilter2-*_"${DEB_ARCH}".deb 2>/dev/null | head -1 || true)"
    [ -n "$VENDOR_DEB" ] || die "编译完成但没找到产出的 deb"
    ok "已生成 $(basename "$VENDOR_DEB")"
  fi

  step "4/7 安装 Canon 驱动（你自备的包）"
  dpkg -i --force-overwrite "$VENDOR_DEB" >/tmp/canon-dpkg.log 2>&1 \
    || { tail -n 15 /tmp/canon-dpkg.log | sed 's/^/    /'; die "dpkg 安装失败"; }
  ldconfig 2>/dev/null || true
  local f
  for f in cmdtocanonij2 cmdtocanonij3 rastertocanonij tocanonij tocnpwg cnijlgmon3; do
    [ -x "/usr/bin/$f" ] || [ -x "/usr/lib/cups/filter/$f" ] || die "缺失 $f"
  done
  ok "filter / backend / 命令 / 库 齐全（$(dpkg -l 2>/dev/null | awk '/cnijfilter2/{print $2" "$3; exit}')）"
}

# ---------------------------- 5. PPD + 持久化 ---------------------------------
install_ppd() {
  if [ "$MODE" = "driverless" ]; then
    step "5/7 跳过 Canon PPD（没有 cnijfilter2 filter，装了也用不了）"; return 0
  fi
  step "5/7 安装 PPD 并持久化"
  local n=0 p
  mkdir -p /usr/share/cups/model
  for p in "$HERE"/ppd/*.ppd; do
    [ -f "$p" ] || continue
    install -m644 "$p" "/usr/share/cups/model/$(basename "$p")"; n=$((n+1))
  done
  ok "G 系列 PPD $n 个装入 /usr/share/cups/model（Canon 官方 GPL-2.0+）"
  if [ "$ALL_PPD" -eq 1 ] && [ -d "$HERE/ppd/all" ]; then
    local m=0
    for p in "$HERE"/ppd/all/*.ppd; do
      [ -f "$p" ] || continue
      install -m644 "$p" "/usr/share/cups/model/$(basename "$p")"; m=$((m+1))
    done
    ok "全部 Canon PPD $m 个已装入"
  fi

  local vol=/etc/cups/canon-ppd drvvol=/etc/cups/canon-drv
  mkdir -p "$vol" "$drvvol"
  cp -f "$HERE"/ppd/*.ppd "$vol"/ 2>/dev/null || true
  cp -f "$VENDOR_DEB" "$drvvol"/ 2>/dev/null || true
  chmod 644 "$vol"/*.ppd 2>/dev/null || true
  mkdir -p /usr/share/ppd/custom
  ln -sfn "$vol" /usr/share/ppd/custom/Canon

  cat > "$vol/restore.sh" <<SH
#!/bin/sh
set -e
for D in $drvvol/cnijfilter2*.deb; do
  [ -f "\$D" ] || continue
  dpkg -i --force-overwrite "\$D" >/dev/null 2>&1 || true
done
mkdir -p /usr/share/cups/model /usr/share/ppd/custom
cp -f $vol/*.ppd /usr/share/cups/model/ 2>/dev/null || true
ln -sfn $vol /usr/share/ppd/custom/Canon
ldconfig 2>/dev/null || true
echo "已恢复 \$(ls $vol/*.ppd 2>/dev/null | wc -l) 个 PPD"
SH
  chmod 755 "$vol/restore.sh"
  ok "持久化: $vol（restore.sh 可在重建后一键恢复）"
}

# ---------------------------- 6. 队列 -----------------------------------------
resolve_model() { LC_ALL=C lpinfo -m 2>/dev/null | awk -v k="${1^^}" 'toupper($0) ~ k {print $1; exit}'; }

create_queue() {
  step "6/7 创建打印队列"
  local q="${QUEUE_NAME:-$MODEL}"
  if [ -z "$PRINTER_IP" ]; then
    warn "未指定 -i/--printer-ip，跳过"
    if [ "$MODE" = "driverless" ]; then
      warn "手动建: lpadmin -p $MODEL -E -v ipp://<打印机IP>/ipp/print -m everywhere"
    else
      warn "手动建: lpadmin -p $MODEL -E -v socket://<打印机IP>:9100 -m $(resolve_model "$MODEL")"
    fi
    return
  fi

  if [ "$MODE" = "driverless" ]; then
    local uri="ipp://${PRINTER_IP}/ipp/print"
    lpadmin -x "$q" 2>/dev/null || true
    if lpadmin -p "$q" -E -v "$uri" -m everywhere >/dev/null 2>&1; then
      lpadmin -d "$q" 2>/dev/null || true; ok "队列 $q -> $uri（everywhere 无驱）"; return
    fi
    if command -v driverless >/dev/null; then
      local tppd=/tmp/canon-driverless-$$.ppd
      driverless "$uri" > "$tppd" 2>/dev/null || true
      if [ -s "$tppd" ] && lpadmin -p "$q" -E -v "$uri" -m "$tppd" >/dev/null 2>&1; then
        lpadmin -d "$q" 2>/dev/null || true; ok "队列 $q -> $uri（driverless 生成的 PPD）"; return
      fi
      rm -f "$tppd"
    fi
    warn "建队列失败：确认打印机开了 IPP/AirPrint 且 $PRINTER_IP 可达"
    return
  fi

  local mm; mm="$(resolve_model "$MODEL")"
  [ -n "$mm" ] || die "找不到 $MODEL 模型，先看: lpinfo -m | grep -i canon"
  lpadmin -x "$q" 2>/dev/null || true
  lpadmin -p "$q" -E -v "socket://${PRINTER_IP}:9100" -m "$mm" >/dev/null 2>&1 || die "建队列失败: $q <- $mm"
  lpadmin -d "$q" 2>/dev/null || true
  ok "队列 $q -> socket://${PRINTER_IP}:9100 ($mm)"
}

# ---------------------------- 7. 验证 -----------------------------------------
loop_test() {
  if [ "$MODE" = "driverless" ]; then
    step "7/7 无驱链路自检（不需要真打印机）"
    local n=0
    command -v driverless >/dev/null && { ok "driverless 可用"; n=$((n+1)); }
    LC_ALL=C lpinfo -m 2>/dev/null | grep -qi 'everywhere' && { ok "everywhere 模型可用"; n=$((n+1)); }
    [ -x /usr/lib/cups/backend/ipp ] && { ok "ipp backend 就位"; n=$((n+1)); }
    [ "$n" -ge 3 ] && ok "三项齐，网络可达 + 打印机支持 AirPrint 即可打印" || warn "有缺项"
    return
  fi
  step "7/7 回环打印验证（不需要真打印机）"
  local mm; mm="$(resolve_model "$MODEL")"
  [ -n "$mm" ] || { warn "找不到模型 $MODEL，跳过"; return; }
  command -v python3 >/dev/null || { warn "无 python3，跳过"; return; }

  local tmpd port=19300; tmpd="$(mktemp -d)"
  cat > "$tmpd/recv.py" <<'PY'
import socket, sys
port, out = int(sys.argv[1]), sys.argv[2]
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", port)); s.listen(1); s.settimeout(25)
try:
    c, _ = s.accept()
    with open(out, "wb") as f:
        while True:
            d = c.recv(65536)
            if not d: break
            f.write(d)
    c.close()
except Exception:
    pass
PY
  nohup python3 "$tmpd/recv.py" "$port" "$tmpd/out.bin" >/dev/null 2>&1 &
  local rpid=$!; sleep 1

  local q="VERIFY_$$"
  lpadmin -x "$q" 2>/dev/null || true
  if ! lpadmin -p "$q" -E -v "socket://127.0.0.1:${port}" -m "$mm" >/dev/null 2>&1; then
    warn "临时队列创建失败，跳过"; kill "$rpid" 2>/dev/null || true; rm -rf "$tmpd"; return
  fi
  printf 'canon online self-test\n' > "$tmpd/t.txt"
  lp -d "$q" "$tmpd/t.txt" >/dev/null 2>&1 || true
  sleep 8
  local size=0
  [ -s "$tmpd/out.bin" ] && size=$(stat -c %s "$tmpd/out.bin")
  if [ "$size" -gt 1000 ]; then
    local hd; hd="$(head -c 120 "$tmpd/out.bin" | tr -d '\0')"
    printf '%s' "$hd" | grep -qi 'ivec' \
      && ok "接到 ${size} 字节，格式 = 佳能原生 IXVEC ✓" \
      || ok "接到 ${size} 字节，头部: ${hd:0:60}"
  else
    warn "没抓到数据，看日志: tail -20 /var/log/cups/error_log"
  fi
  lpadmin -x "$q" 2>/dev/null || true
  kill "$rpid" 2>/dev/null || true
  rm -rf "$tmpd"
}

install_buildtools() {
  step "可选：在线安装编译工具链"
  [ "$WITH_BUILD" -eq 1 ] || return 0
  if command -v gcc >/dev/null && [ -f /usr/include/cups/cups.h ]; then ok "工具链已齐，跳过"; return 0; fi
  ok "apt 安装 build-essential dpkg-dev autoconf automake libtool pkg-config libcups2-dev"
  apt_install build-essential dpkg-dev autoconf automake libtool pkg-config libcups2-dev libcupsimage2-dev
  command -v gcc >/dev/null && ok "gcc $(gcc -dumpversion) 就绪" || warn "工具链未装全，见 /tmp/canon-apt.log"
}

summary() {
  step "完成"
  case "$MODE" in
    driverless)
      ok "架构 $ARCH / 系统 $OS_ID $CODENAME / 模式: IPP/AirPrint 无驱（在线版）"
      echo "    建队列  : lpadmin -p G5080 -E -v ipp://<打印机IP>/ipp/print -m everywhere"
      ;;
    *)
      ok "架构 $ARCH / 系统 $OS_ID $CODENAME / 模式: Canon 原厂驱动（你自备的包，在线版）"
      echo "    墨量    : /usr/bin/cnijlgmon3（需打印机网络可达）"
      echo "    重建恢复: /etc/cups/canon-ppd/restore.sh"
      ;;
  esac
  echo "    看状态  : lpstat -p -d ; lpstat -W all -o"
  echo "    许可信息: 本目录 COMPLIANCE.md / LICENSES/"
}

main() {
  echo "Canon CUPS 在线安装（许可合规版）  |  $(uname -m)"
  check_env
  fetch_canon_source
  detect_mode
  if [ "$VERIFY_ONLY" -eq 1 ]; then loop_test; summary; exit 0; fi
  verify_bundle
  install_cups
  ensure_cupsd_running
  install_driver
  install_ppd
  install_buildtools
  create_queue
  [ "$DO_TEST" -eq 1 ] && loop_test || true
  summary
}

main "$@"
