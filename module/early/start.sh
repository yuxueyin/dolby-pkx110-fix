#!/system/bin/sh
# 在 init 执行完同步检查后启动，避免等待 init 自己处理 ctl.start。
P=${0%/*}
boot=$(cat /proc/sys/kernel/random/boot_id)
[ -n "$boot" ] && [ "$(cat "$P/ready" 2>/dev/null)" = "$boot" ] && [ ! -e "$P/blocked" ] || exit 0
for service in mio-dolby-hidl mio-dolby-dms mio-dolby-codec; do
    if ! setprop ctl.start "$service"; then
        rm -f "$P/ready"
        echo "无法启动杜比服务：$service" > "$P/blocked"
        for service in mio-dolby-codec mio-dolby-dms mio-dolby-hidl; do setprop ctl.stop "$service"; done
        sync
        exit 1
    fi
done
