#!/usr/bin/env bash
# ============================================================================
# 把「固定机型 + 插件选择」翻译成一份 .config 种子
#
#   bash scripts/gen-config.sh build/seed.config
#
# 输入全部走环境变量（工作流里的 INPUT_*）：
#   INPUT_PASSWALL / INPUT_OPENCLASH / INPUT_ISTORE / INPUT_ADGUARDHOME
#   INPUT_ZEROTIER / INPUT_UPNP_WOL_DDNS / INPUT_DISKMAN / INPUT_DIAG_TOOLS
#   INPUT_INITRAMFS / INPUT_EXTRA_PACKAGES
#
# 输出：
#   <out>                        .config 种子（交给 cp -> ponwrt/.config）
#   <out 同目录>/expected-packages.txt   期望进固件的包名，编译后拿 manifest 逐项核对
# ============================================================================
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="${1:-build/seed.config}"

# 本仓库只编译原装联通版 HG5585F（fiberhome_hg5585f-cu）
DEVICE="fiberhome_hg5585f-cu"
PASSWALL="${INPUT_PASSWALL:-standard}"
OPENCLASH="${INPUT_OPENCLASH:-false}"
ISTORE="${INPUT_ISTORE:-false}"
ADGUARDHOME="${INPUT_ADGUARDHOME:-false}"
ZEROTIER="${INPUT_ZEROTIER:-false}"
UPNP_WOL_DDNS="${INPUT_UPNP_WOL_DDNS:-true}"
DISKMAN="${INPUT_DISKMAN:-false}"
DIAG_TOOLS="${INPUT_DIAG_TOOLS:-true}"
INITRAMFS="${INPUT_INITRAMFS:-true}"
EXTRA_PACKAGES="${INPUT_EXTRA_PACKAGES:-}"

is_true() {
  case "${1:-false}" in
    true|TRUE|True|1|yes|on) return 0 ;;
    *) return 1 ;;
  esac
}

frag() {
  local name="$1"
  local f="$REPO_ROOT/configs/plugins/${name}"
  if [ ! -f "$f" ]; then
    echo "ERROR: 找不到插件片段 $f" >&2
    exit 1
  fi
  {
    echo ""
    echo "# ===== ${name} ====="
    cat "$f"
  } >> "$OUT"
}

mkdir -p "$(dirname "$OUT")"
: > "$OUT"

# ---------- 1. 基础 + 机型 ----------
{
  echo "# 由 scripts/gen-config.sh 自动生成，请改 configs/ 下的片段而不是改这里"
  echo "# device=${DEVICE} passwall=${PASSWALL} openclash=${OPENCLASH} istore=${ISTORE}"
  echo ""
  cat "$REPO_ROOT/configs/base.config"
  echo ""
  echo "# ===== 机型（PonWrt / ImmortalWrt 多机型配置格式） ====="
  echo "CONFIG_TARGET_DEVICE_airoha_an7581_DEVICE_${DEVICE}=y"
  if is_true "$INITRAMFS"; then
    echo "# 首刷/救砖用的 recovery 内存版"
    echo "CONFIG_TARGET_ROOTFS_INITRAMFS=y"
  fi
} >> "$OUT"

# ---------- 2. PassWall ----------
case "$PASSWALL" in
  none)
    echo "PassWall: 跳过" ;;
  standard)
    frag passwall-core.config ;;
  full)
    frag passwall-core.config
    frag passwall-full.config ;;
  *)
    echo "ERROR: passwall 档位只支持 none / standard / full，收到 ${PASSWALL}" >&2
    exit 1 ;;
esac

# ---------- 3. 其他插件 ----------
if is_true "$OPENCLASH";      then frag openclash.config;      fi
if is_true "$ISTORE";         then frag istore.config;         fi
if is_true "$ADGUARDHOME";    then frag adguardhome.config;    fi
if is_true "$ZEROTIER";       then frag zerotier.config;       fi
if is_true "$UPNP_WOL_DDNS";  then frag upnp-wol-ddns.config;  fi
if is_true "$DISKMAN";        then frag diskman.config;        fi
if is_true "$DIAG_TOOLS";     then frag diag-tools.config;     fi

# ---------- 4. 额外包 ----------
# `!包名` 表示强制排除，优先级最高：先把它从上面的插件片段里删干净，再写"未选中"。
if [ -n "$EXTRA_PACKAGES" ]; then
  for p in $EXTRA_PACKAGES; do
    case "$p" in
      '!'*)
        name=${p#!}
        if grep -qxF "CONFIG_PACKAGE_${name}=y" "$OUT"; then
          echo "NOTE: ${name} 在插件片段里被选中，但 extra_packages 用 ! 排除了 —— 以排除为准"
        fi
        sed -i "\\|^CONFIG_PACKAGE_${name}=y$|d" "$OUT"
        ;;
    esac
  done

  {
    echo ""
    echo "# ===== 额外包（工作流 extra_packages 输入） ====="
  } >> "$OUT"
  for p in $EXTRA_PACKAGES; do
    case "$p" in
      '!'*) echo "# CONFIG_PACKAGE_${p#!} is not set" >> "$OUT" ;;
      *)    echo "CONFIG_PACKAGE_${p}=y" >> "$OUT" ;;
    esac
  done
fi

# ---------- 5. 期望包清单（去掉 _INCLUDE_ 这类开关项，它们不是包） ----------
EXPECTED="$(dirname "$OUT")/expected-packages.txt"
grep -E '^CONFIG_PACKAGE_[A-Za-z0-9_.+-]+=y$' "$OUT" \
  | sed -e 's/^CONFIG_PACKAGE_//' -e 's/=y$//' \
  | grep -v '_INCLUDE_' \
  | sort -u > "$EXPECTED"

echo "===== 种子生成完成 ====="
echo "  机型      : ${DEVICE}"
echo "  PassWall  : ${PASSWALL}"
echo "  OpenClash : ${OPENCLASH}"
echo "  iStore    : ${ISTORE}"
echo "  其他      : adguardhome=${ADGUARDHOME} zerotier=${ZEROTIER} upnp/wol/ddns=${UPNP_WOL_DDNS} diskman=${DISKMAN} diag=${DIAG_TOOLS}"
echo "  initramfs : ${INITRAMFS}"
echo "  包数量    : $(wc -l < "$EXPECTED")（详见 ${EXPECTED}）"
