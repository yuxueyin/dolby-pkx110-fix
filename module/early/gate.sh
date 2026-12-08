#!/system/bin/sh
# Hybrid Mount 加载完之后、杜比服务启动之前运行。
# 清单已换但杜比文件没到位时，系统会一直等杜比解码服务，所以改为停用并自动重启一次。
P=${0%/*}
ID=dolby_pkx110_fix
M=/data/adb/modules/$ID
T=/dev/.mio_dolby
exec > "$P/gate.log" 2>&1
tab=$(printf '\t')
boot=$(cat /proc/sys/kernel/random/boot_id)
sha() { set -- $(sha256sum "$1" 2>/dev/null); echo "$1"; }
why=
n=0
rm -f "$P/ready"
[ -n "$boot" ] || exit 1
release_staging() {
    [ ! -d "$T" ] || { umount -l "$T" && rmdir "$T"; }
}
if [ "$(cat "$P/bound" 2>/dev/null)" != "$boot" ]; then
    # 没有完成记录，再看清单是不是换到一半被打断
    while IFS="$tab" read -r source target stock ours label; do
        [ "$(sha "$target")" != "$ours" ] || why='清单替换没有完整结束'
    done < "$P/vintf.tsv"
    if [ -z "$why" ]; then
        release_staging
        echo 'INACTIVE 本次开机没有替换清单'
        exit 0
    fi
elif [ ! -d "$M" ]; then why='模块目录不存在'
elif [ -e "$M/remove" ]; then why='模块正在卸载'
elif [ -e "$M/disable" ]; then why='模块已停用'
elif [ "$(cat "$M/.runtime/refuse.boot" 2>/dev/null)" = "$boot" ]; then
    why=$(cat "$M/.runtime/refuse")
    [ -n "$why" ] || why='Hybrid Mount 不可用'
elif [ -e "$M/skip_mount" ] || [ "$(cat "$M/.runtime/mount.boot" 2>/dev/null)" != "$boot" ]; then
    why='本次开机没有允许 Hybrid Mount 加载模块'
else
    while IFS="$tab" read -r source target size label; do
        n=$((n+1))
        if [ ! -f "$target" ] || [ -L "$target" ]; then why="Hybrid Mount 没有加载：$target"; break; fi
        if [ "$(stat -c %s "$target")" != "$size" ]; then why="文件大小不对：$target"; break; fi
        if [ "$(stat -c %C "$target")" != "$label" ]; then why="文件标签不对：$target"; break; fi
        if ! cmp -s "$M/$source" "$target"; then why="文件内容不对：$target"; break; fi
    done < "$P/files.tsv"
    [ -n "$why" ] || [ "$n" -gt 0 ] || why='文件清单为空'
fi

good() {
    [ -f "$1" ] && [ ! -L "$1" ] &&
        [ "$(sha "$1")" = "$ours" ] && [ "$(stat -c %C "$1")" = "$label" ]
}
if [ -z "$why" ]; then
    echo "FILES_OK $n"
    n=0
    while IFS="$tab" read -r source target stock ours label; do
        n=$((n+1))
        good "$target" && continue
        # 父目录被 OverlayFS 覆盖时，从内存盘重新挂载；从未验证的内容上禁止继续。
        if [ ! -f "$target" ] || [ -L "$target" ] || [ "$(sha "$target")" != "$stock" ] || ! good "$T/$n" ||
            ! mount -o bind "$T/$n" "$target" || ! good "$target"; then
            why="系统清单校验或恢复失败：$target"
            break
        fi
        echo "REBOUND $target"
    done < "$P/vintf.tsv"
    [ -n "$why" ] || [ "$n" = 2 ] || why='清单记录不完整'
fi
release_staging || echo 'WARN 清单内存盘未能卸下'
if [ -z "$why" ]; then
    echo "$boot" > "$P/ready.tmp" && mv -f "$P/ready.tmp" "$P/ready" || why='无法记录启动授权'
fi
if [ -n "$why" ]; then
    echo "FALLBACK $why"
    echo "$why" > "$P/blocked"
    [ ! -d "$M" ] || touch "$M/skip_mount"
    sync
    # 只有确认停用标记写成功才重启，避免反复重启
    if [ -s "$P/blocked" ] && [ ! -e "$P/rebooted" ]; then
        : > "$P/rebooted"
        sync
        [ -e "$P/rebooted" ] && reboot
    fi
    exit 0
fi

# 只整理杜比数据目录的权限，不删除、不重建数据库
D=/data/vendor/dolby
prepare_data() {
    [ ! -L "$D" ] || { echo 'DATA 目录是链接，跳过'; return 1; }
    mkdir -p "$D" && [ "$(readlink -f "$D")" = "$D" ] || { echo 'DATA 目录异常，跳过'; return 1; }
    chown 1013:1013 "$D" && chmod 0770 "$D" && chcon u:object_r:vendor_data_file:s0 "$D" || return 1
    for name in dax_sqlite3.db dax_sqlite3.db-wal dax_sqlite3.db-shm dax_sqlite3.db-journal; do
        f="$D/$name"
        [ -e "$f" ] || [ -L "$f" ] || continue
        [ -f "$f" ] && [ ! -L "$f" ] && [ "$(stat -c %h "$f")" = 1 ] || { echo "DATA 跳过异常文件 $f"; continue; }
        chown 1013:1013 "$f" && chmod 0600 "$f" && chcon u:object_r:vendor_data_file:s0 "$f" || return 1
    done
}
if prepare_data; then echo DATA_OK; else echo DATA_FAILED; fi
echo "GATE_OK $(cat /proc/uptime)"
