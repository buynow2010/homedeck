#!/bin/sh
# HomeDeck (NX5 7-inch Panel) One-Command On-Device Installer
# Version: 1.6.5
# Usage (on device telnet):
#   curl -kfsSL https://cdn.jsdelivr.net/gh/buynow2010/homedeck@main/install.sh | sh

main() {
set -eu

VERSION="1.6.5"
PAYLOAD_SHA256="afc57f83d3c7446af96e1418151b2cb0021c5425404d0df04e49aa2367d6a821"
PAYLOAD_SIZE="7421537"
LOGO_MD5="04ba76359dfe6df9f7ffdc1f4eb14e39"
PART1_SHA="bbdbd695731aa49cfe92a2936be9311b17c17313b58a35897824966a09743427"
PART2_SHA="e455b1eb4f69ccb59551ce897ce11a2fe49be524157548134084cbeb88ca41b2"
PART3_SHA="2b4594fb54e2d9ed7ddfe2846868d7645d0cdd7ca8489c560d2a2e6bd6990e7a"

CDN_BASE="https://cdn.jsdelivr.net/gh/buynow2010/homedeck@main/dist"
REL_URL="https://github.com/buynow2010/homedeck/releases/download/v${VERSION}/homedeck-flash-${VERSION}.tar.gz"
GHFAST_URL="https://ghfast.top/${REL_URL}"

NXHOME="/data/nxhome"
WORKDIR="/tmp/hd-inst"
LOGO_BAK="$NXHOME/logo-partition.bak"

say()  { printf '[HomeDeck] %s\n' "$*"; }
ok()   { printf '[HomeDeck] [OK] %s\n' "$*"; }
fail() { printf '[HomeDeck] [FAIL] %s\n' "$*" >&2; exit 1; }

cleanup() {
    rm -rf "$WORKDIR" 2>/dev/null || true
}
trap cleanup EXIT

sha256_file() {
    sha256sum "$1" | awk '{print $1}'
}

md5_file() {
    md5sum "$1" | awk '{print $1}'
}

say "=============================================="
say " HomeDeck v${VERSION} 一键刷机安装程序"
say "=============================================="
say "风险提示：刷机过程请勿断电。安装完成后如需回原厂，"
say "可在网页后台「系统更新 -> 恢复出厂」一键无损还原。"
say "3 秒后自动开始安装（按 Ctrl+C 可取消）..."
sleep 1; printf '3... '; sleep 1; printf '2... '; sleep 1; printf '1...\n'

# ------------------------------------------------------------------
# Step 1: 6-invariant hardware check (same guard as flash.py)
# ------------------------------------------------------------------
say "[1/6] 正在校验 NX5 硬件与系统环境..."
for cmd in curl tar gzip sha256sum md5sum dd awk sed tr cut; do
    command -v "$cmd" >/dev/null 2>&1 || fail "缺少系统命令: $cmd"
done
MTD_WRITE=""
if command -v mtd_write >/dev/null 2>&1; then
    MTD_WRITE="$(command -v mtd_write)"
elif [ -x /system/user/bin/mtd_write ]; then
    MTD_WRITE="/system/user/bin/mtd_write"
else
    fail "未找到 /system/user/bin/mtd_write，拒绝继续"
fi

[ -r /proc/device-tree/compatible ] && grep -q "dpchip,nx5" /proc/device-tree/compatible \
    || fail "硬件不匹配：非 dpchip,nx5 平台，拒绝刷机"
uname -a | grep -q "Linux NX5 4.9.138" \
    || fail "内核不匹配：非 Linux NX5 4.9.138，拒绝刷机"
ls /sys/bus/i2c/devices 2>/dev/null | grep -q "0-0040" \
    || fail "触摸芯片不匹配：未发现 I2C 0-0040，拒绝刷机"
FB_SZ="$(cat /sys/class/graphics/fb0/virtual_size 2>/dev/null | tr -d ' \r\n')"
case "$FB_SZ" in
    1024,1200|1024,600) ;;
    *) fail "屏幕分辨率不匹配（virtual_size=${FB_SZ}），拒绝刷机" ;;
esac
[ -e /dev/vo ] && [ -e /dev/fb0 ] && [ -e /dev/input/event0 ] \
    || fail "缺少核心显示/输入设备节点（/dev/vo, /dev/fb0, /dev/input/event0）"
[ -r /etc/init.d/Sinit ] && grep -q "data_app.sh" /etc/init.d/Sinit \
    || fail "原厂启动脚本 /etc/init.d/Sinit 缺少 data_app.sh 入口，拒绝刷机"
grep "mtd2:" /proc/mtd 2>/dev/null | grep -q "00080000" \
    && grep "mtd2:" /proc/mtd 2>/dev/null | grep -q "logo" \
    || fail "mtd2 开机图分区结构不匹配（非 512KB logo 分区），拒绝刷机"

# Free space check (/data >= 25MB, /tmp >= 16MB)
DATA_KB="$(df -k /data | awk 'NF>=4{a=$(NF-2)} END{print a}')"
TMP_KB="$(df -k /tmp  | awk 'NF>=4{a=$(NF-2)} END{print a}')"
[ "${DATA_KB:-0}" -ge 25600 ] || fail "/data 剩余空间不足（当前 ${DATA_KB}KB，需至少 25600KB）"
[ "${TMP_KB:-0}"  -ge 16384 ] || fail "/tmp 剩余空间不足（当前 ${TMP_KB}KB，需至少 16384KB）"

# Device state check
MODE="fresh"
PREV_VER=""
if [ -f "$NXHOME/slots/current" ]; then
    CUR_SLOT="$(tr -d ' \r\n' < "$NXHOME/slots/current")"
    if [ -f "$NXHOME/update/state.json" ] && grep -q '"pending_slot"[[:space:]]*:[[:space:]]*"[ab]"' "$NXHOME/update/state.json"; then
        fail "检测到存在待确认的 OTA 升级（pending_slot），请先重启完成升级后再试"
    fi
    MODE="reinstall"
    [ -f "$NXHOME/slots/$CUR_SLOT/VERSION" ] && PREV_VER="$(tr -d ' \r\n' < "$NXHOME/slots/$CUR_SLOT/VERSION")"
fi

# Machine code check (deterministic from eth0|wlan0 MAC)
ETH0_MAC="$(cat /sys/class/net/eth0/address 2>/dev/null | tr 'A-F' 'a-f' | tr -d ' \r\n')"
WLAN0_MAC="$(cat /sys/class/net/wlan0/address 2>/dev/null | tr 'A-F' 'a-f' | tr -d ' \r\n')"
case "$ETH0_MAC" in
    00:00:00:00:00:00|"") fail "无法读取有效的 eth0 MAC 地址（$ETH0_MAC）" ;;
    ??:??:??:??:??:??) ;;
    *) fail "eth0 MAC 格式异常（$ETH0_MAC）" ;;
esac
case "$WLAN0_MAC" in
    00:00:00:00:00:00|"") fail "无法读取有效的 wlan0 MAC 地址（$WLAN0_MAC）" ;;
    ??:??:??:??:??:??) ;;
    *) fail "wlan0 MAC 格式异常（$WLAN0_MAC）" ;;
esac
MC_HEX="$(printf '%s|%s' "$ETH0_MAC" "$WLAN0_MAC" | sha256sum | awk '{print $1}' | cut -c1-12 | tr 'a-f' 'A-F')"
MACHINE_CODE="HD-$(printf '%s' "$MC_HEX" | cut -c1-4)-$(printf '%s' "$MC_HEX" | cut -c5-8)-$(printf '%s' "$MC_HEX" | cut -c9-12)"

if [ -f "$NXHOME/webcfg/machine.code" ]; then
    HAVE_MC="$(tr -d ' \r\n' < "$NXHOME/webcfg/machine.code")"
    if [ -n "$HAVE_MC" ] && [ "$HAVE_MC" != "$MACHINE_CODE" ]; then
        fail "设备已有 machine.code ($HAVE_MC) 与网卡计算值 ($MACHINE_CODE) 不一致，拒绝覆盖"
    fi
fi

ok "硬件校验通过（NX5 7寸屏 | 模式=${MODE} | 机器码=${MACHINE_CODE} | /data剩余=$((DATA_KB/1024))MB）"

# ------------------------------------------------------------------
# Step 2: Download & SHA-256 verify payload (jsDelivr 3 parts -> Release fallback)
# ------------------------------------------------------------------
say "[2/6] 正在下载 HomeDeck v${VERSION} 固件包（约 5.6 MB）..."
rm -rf "$WORKDIR"
mkdir -p "$WORKDIR"
TARBALL="$WORKDIR/payload.tar.gz"

download_parts_cdn() {
    p_idx=1
    for want_sha in "$PART1_SHA" "$PART2_SHA" "$PART3_SHA"; do
        pname="flash-${p_idx}.part"
        pfile="$WORKDIR/$pname"
        say "  -> 从高速 CDN 下载分片 ${p_idx}/3 (${pname})..."
        if ! curl -kfsSL --connect-timeout 10 --max-time 90 --retry 2 "$CDN_BASE/$pname" -o "$pfile"; then
            rm -f "$WORKDIR"/flash-*.part
            return 1
        fi
        got_sha="$(sha256_file "$pfile")"
        if [ "$got_sha" != "$want_sha" ]; then
            say "  ! 分片 ${p_idx} 校验不符（期望 ${want_sha}，实际 ${got_sha}）"
            rm -f "$WORKDIR"/flash-*.part
            return 1
        fi
        p_idx=$((p_idx + 1))
    done
    cat "$WORKDIR/flash-1.part" "$WORKDIR/flash-2.part" "$WORKDIR/flash-3.part" > "$TARBALL"
    rm -f "$WORKDIR"/flash-*.part
    return 0
}

DOWNLOADED=0
if download_parts_cdn; then
    DOWNLOADED=1
else
    say "  CDN 下载未成功，切换备用源（GitHub Release）..."
    for url in "$REL_URL" "$GHFAST_URL"; do
        say "  -> 尝试下载: $url"
        if curl -kfsSL --connect-timeout 12 --max-time 180 "$url" -o "$TARBALL"; then
            DOWNLOADED=1
            break
        fi
        rm -f "$TARBALL"
    done
fi

[ "$DOWNLOADED" = "1" ] && [ -f "$TARBALL" ] || fail "固件包下载失败，请检查屏幕 WiFi 是否可连公网后重试"

GOT_SHA="$(sha256_file "$TARBALL")"
[ "$GOT_SHA" = "$PAYLOAD_SHA256" ] || fail "固件包 SHA-256 校验失败（期望 $PAYLOAD_SHA256，实际 $GOT_SHA），已中止安装"
ok "固件包下载并校验通过（SHA-256: ${GOT_SHA}）"

# ------------------------------------------------------------------
# Step 3: Extract & stage files onto /data/nxhome
# ------------------------------------------------------------------
say "[3/6] 正在解压并写入底座与固件文件..."
STAGE="$NXHOME/.hd_stage_tmp"
rm -rf "$STAGE"
mkdir -p "$STAGE"
tar -xzf "$TARBALL" -C "$STAGE"
rm -f "$TARBALL"

for req in slot/runtime slot/nx_gateway slot/nx_webcfg slot/nx_cfgcheck slot/nx_buttons slot/nx_update slot/VERSION config/nxhome-boot.sh config/gpio83feed.sh logo/logo-partition.bin; do
    [ -f "$STAGE/$req" ] || fail "固件包内容不完整，缺少: $req"
done

# Verify staged logo MD5 before touching anything
GOT_LOGO_MD5="$(md5_file "$STAGE/logo/logo-partition.bin")"
[ "$GOT_LOGO_MD5" = "$LOGO_MD5" ] || fail "开机图 MD5 校验失败（期望 $LOGO_MD5，实际 $GOT_LOGO_MD5）"

# Install base config tree atomically (preserves permissions, avoids ETXTBSY on running bins, never touches user webcfg data)
mkdir -p "$NXHOME/webcfg" "$NXHOME/slots" "$NXHOME/update"
(cd "$STAGE/config" && find . -type f | sed 's|^\./||') | while IFS= read -r rel; do
    dst="$NXHOME/$rel"
    mkdir -p "${dst%/*}"
    cp -p "$STAGE/config/$rel" "$dst.hdnew"
    mv -f "$dst.hdnew" "$dst"
done

# Ensure machine.code exists
if [ ! -f "$NXHOME/webcfg/machine.code" ]; then
    printf '%s\n' "$MACHINE_CODE" > "$NXHOME/webcfg/machine.code.hdnew"
    mv "$NXHOME/webcfg/machine.code.hdnew" "$NXHOME/webcfg/machine.code"
fi

# Stage slot/a binaries
if [ "$MODE" = "reinstall" ]; then
    rm -rf "$NXHOME/slots/a.new"
    mkdir -p "$NXHOME/slots/a.new"
    cp "$STAGE/slot/"* "$NXHOME/slots/a.new/"
    chmod 755 "$NXHOME/slots/a.new/runtime" "$NXHOME/slots/a.new/nx_gateway" \
              "$NXHOME/slots/a.new/nx_webcfg" "$NXHOME/slots/a.new/nx_cfgcheck" \
              "$NXHOME/slots/a.new/nx_buttons" "$NXHOME/slots/a.new/nx_update"
    [ -f "$NXHOME/slots/a.new/nx_monitor" ] && chmod 755 "$NXHOME/slots/a.new/nx_monitor"
    [ -f "$NXHOME/slots/a.new/nx_voice" ] && chmod 755 "$NXHOME/slots/a.new/nx_voice"
    chmod 644 "$NXHOME/slots/a.new/VERSION"
else
    rm -rf "$NXHOME/slots/a"
    mkdir -p "$NXHOME/slots/a"
    cp "$STAGE/slot/"* "$NXHOME/slots/a/"
    chmod 755 "$NXHOME/slots/a/runtime" "$NXHOME/slots/a/nx_gateway" \
              "$NXHOME/slots/a/nx_webcfg" "$NXHOME/slots/a/nx_cfgcheck" \
              "$NXHOME/slots/a/nx_buttons" "$NXHOME/slots/a/nx_update"
    [ -f "$NXHOME/slots/a/nx_monitor" ] && chmod 755 "$NXHOME/slots/a/nx_monitor"
    [ -f "$NXHOME/slots/a/nx_voice" ] && chmod 755 "$NXHOME/slots/a/nx_voice"
    chmod 644 "$NXHOME/slots/a/VERSION"
fi
ok "底座与 v${VERSION} 固件文件写入完成"

# ------------------------------------------------------------------
# Step 4: Backup & write mtd2 brand boot logo (with read-back verify)
# ------------------------------------------------------------------
say "[4/6] 正在检查并写入 HomeDeck 开机品牌图分区（mtd2）..."
LOGO_CUR="$WORKDIR/logo-cur.bin"
dd if=/dev/mtd2ro of="$LOGO_CUR" bs=65536 2>/dev/null || fail "读取当前 mtd2 分区失败"
CUR_LOGO_MD5="$(md5_file "$LOGO_CUR")"

if [ "$CUR_LOGO_MD5" = "$LOGO_MD5" ]; then
    ok "mtd2 分区已是 HomeDeck 品牌图，跳过刷写"
else
    if [ ! -f "$LOGO_BAK" ]; then
        cp "$LOGO_CUR" "$LOGO_BAK.hdnew"
        sync
        mv "$LOGO_BAK.hdnew" "$LOGO_BAK"
        [ "$(md5_file "$LOGO_BAK")" = "$CUR_LOGO_MD5" ] || fail "原厂开机图备份校验失败，拒绝刷写 mtd2"
        ok "已备份原厂开机图至 $LOGO_BAK（恢复出厂用）"
    fi
    if ! "$MTD_WRITE" /dev/mtd2 "$STAGE/logo/logo-partition.bin"; then
        say "  ! mtd_write 写入失败，正在自动还原原厂开机图..."
        "$MTD_WRITE" /dev/mtd2 "$LOGO_BAK" || true
        fail "mtd2 刷写失败，已尝试还原原厂图并中止安装"
    fi
    dd if=/dev/mtd2ro of="$LOGO_CUR" bs=65536 2>/dev/null || true
    NEW_LOGO_MD5="$(md5_file "$LOGO_CUR")"
    if [ "$NEW_LOGO_MD5" != "$LOGO_MD5" ]; then
        say "  ! mtd2 读回校验失败，正在自动还原原厂开机图..."
        "$MTD_WRITE" /dev/mtd2 "$LOGO_BAK" || true
        fail "mtd2 读回 MD5 不符（期望 $LOGO_MD5，实际 $NEW_LOGO_MD5），已中止安装"
    fi
    ok "开机品牌图写入并读回校验通过"
fi

# Clean staging dir
rm -rf "$STAGE"

# ------------------------------------------------------------------
# Step 5: Atomic slot switch, state.json & boot hook
# ------------------------------------------------------------------
say "[5/6] 正在写入开机启动钩子与槽位状态..."
if [ "$MODE" = "reinstall" ]; then
    rm -rf "$NXHOME/slots/a.old"
    [ -d "$NXHOME/slots/a" ] && mv "$NXHOME/slots/a" "$NXHOME/slots/a.old"
    if ! mv "$NXHOME/slots/a.new" "$NXHOME/slots/a"; then
        [ -d "$NXHOME/slots/a.old" ] && mv "$NXHOME/slots/a.old" "$NXHOME/slots/a"
        fail "原子切换 slots/a 失败，已回退旧槽"
    fi
    rm -rf "$NXHOME/slots/a.old" "$NXHOME/slots/b"
fi

printf 'a\n' > "$NXHOME/slots/current.hdnew"
mv "$NXHOME/slots/current.hdnew" "$NXHOME/slots/current"

NOW_TS="$(date +%s 2>/dev/null || echo 0)"
if [ "$MODE" = "reinstall" ]; then
    printf '{"state":"confirmed","current_slot":"a","good_slot":"a","pending_slot":"","version":"%s","prev_version":"%s","updated_at":%s,"detail":"install.sh reinstall: single slot a updated"}\n' \
        "$VERSION" "$PREV_VER" "$NOW_TS" > "$NXHOME/update/state.json.hdnew"
else
    printf '{"state":"provisioned","current_slot":"a","good_slot":"a","pending_slot":"","version":"%s","prev_version":"","updated_at":%s,"detail":"slot a provisioned by install.sh"}\n' \
        "$VERSION" "$NOW_TS" > "$NXHOME/update/state.json.hdnew"
fi
mv "$NXHOME/update/state.json.hdnew" "$NXHOME/update/state.json"

mkdir -p /data/bin
if [ ! -f /data/bin/data_app.sh ]; then
    printf '#!/bin/sh\n# Sinit hook marker (M5 nxhome)\n' > /data/bin/data_app.sh
fi
cp "$NXHOME/nxhome-boot.sh" /data/bin/start_app.sh.hdnew
chmod 755 /data/bin/start_app.sh.hdnew
mv /data/bin/start_app.sh.hdnew /data/bin/start_app.sh

BOOT_MD5_A="$(md5_file /data/bin/start_app.sh)"
BOOT_MD5_B="$(md5_file "$NXHOME/nxhome-boot.sh")"
[ "$BOOT_MD5_A" = "$BOOT_MD5_B" ] || fail "开机脚本双入口 MD5 校验不一致（$BOOT_MD5_A != $BOOT_MD5_B）"
ok "开机启动钩子写入并校验一致"

# ------------------------------------------------------------------
# Step 6: Sync & reboot
# ------------------------------------------------------------------
say "[6/6] 正在落盘同步并重启进入 HomeDeck v${VERSION}..."
cleanup
sync
sync
say "=============================================="
say " 安装完成！屏幕即将重启（约 30 秒进入引导页）"
say " 重启后请用手机/电脑浏览器访问屏幕 IP 进行配置"
say " 机器码：${MACHINE_CODE}"
say "=============================================="
sleep 1
reboot
}

main "$@"
