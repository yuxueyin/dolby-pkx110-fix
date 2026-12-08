# 各脚本共用；使用前先设置 M
ID=dolby_pkx110_fix
OLD_ID=mio_dolby_c17_generated
TEST_ID=dolby_pjz110_nm  # 之前的测试版，服务同名，不能同时装
UPSTREAM_ID=dolby_pjz110_fix
BB=/data/adb/ksu/bin/busybox
HYBRID_DIR=/data/adb/modules/hybrid_mount
HYBRID_MIN=602006999
DOLBY_APP=org.lunaris.dolby
LOGS=/data/adb/$ID/logs
BASE_DESC='杜比音效和解码。适用于 PKX110、Android 17，需要 Hybrid Mount 6.2.6 或更新。'

boot_id() { cat /proc/sys/kernel/random/boot_id; }

preinit_dir() {
    local p
    p=$(cat "$M/preinit-path" 2>/dev/null)
    case "$p" in
        /metadata/vold/ksu/$ID|/metadata/watchdog/ksu/$ID|/metadata/ksu/$ID) echo "$p"; return 0 ;;
    esac
    return 1
}

# 与 KernelSU 自己选的位置保持一致
pick_preinit_dir() {
    if [ -d /metadata/vold/ksu ]; then echo /metadata/vold/ksu/$ID
    elif [ -d /metadata/watchdog ]; then echo /metadata/watchdog/ksu/$ID
    else echo /metadata/ksu/$ID; fi
}

is_prepared() {
    local boot
    boot=$(boot_id)
    [ -n "$P" ] && [ -n "$boot" ] && [ "$(cat "$P/bound" 2>/dev/null)" = "$boot" ]
}

is_active() {
    local boot
    boot=$(boot_id)
    [ -n "$P" ] && [ -n "$boot" ] && [ "$(cat "$P/ready" 2>/dev/null)" = "$boot" ]
}

# 没问题时不输出；有问题时输出原因
hybrid_problem() {
    local code
    [ "$(readlink -f /data/adb/metamodule)" = "$HYBRID_DIR" ] || { echo '当前元模块不是 Hybrid Mount'; return; }
    [ ! -e "$HYBRID_DIR/disable" ] && [ ! -e "$HYBRID_DIR/remove" ] || { echo 'Hybrid Mount 已停用'; return; }
    code=$(sed -n 's/^versionCode=//p' "$HYBRID_DIR/module.prop" | head -n 1)
    case "$code" in ''|*[!0-9]*) echo '读不到 Hybrid Mount 版本'; return ;; esac
    [ "$code" -ge "$HYBRID_MIN" ] || { echo 'Hybrid Mount 版本低于 6.2.6'; return; }
    [ -x "$HYBRID_DIR/hybrid-mount" ] || { echo 'Hybrid Mount 程序不可执行'; return; }
}

# 读配置，只认 0 和 1
conf() { sed -n "s/^$1=\([01]\).*/\1/p" "$M/config.conf" 2>/dev/null | tail -n 1; }
# 读 0~3 档位配置（用于 AC4_TUNE）
conf_tune() { sed -n "s/^$1=\([0-3]\).*/\1/p" "$M/config.conf" 2>/dev/null | tail -n 1; }

# 把错误记进长期日志：重启、更新模块都不会丢，最多留 400 行
note() {
    [ "$(conf SAVE_LOG)" != 0 ] || return 0
    (
        umask 077
        mkdir -p "$LOGS" && echo "$(date '+%F %T') $*" >> "$LOGS/errors.log" || exit 0
        if [ "$(wc -l < "$LOGS/errors.log")" -gt 400 ]; then
            tail -n 300 "$LOGS/errors.log" > "$LOGS/errors.tmp" && mv -f "$LOGS/errors.tmp" "$LOGS/errors.log"
        fi
    )
}

set_status() {
    sed -i "s|^description=.*|description=[$1] $BASE_DESC|" "$M/module.prop"
}
