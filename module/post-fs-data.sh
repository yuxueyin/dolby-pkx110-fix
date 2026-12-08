#!/system/bin/sh
# 在 Hybrid Mount 扫描模块前检查本次开机是否允许挂载。
M=${0%/*}
. "$M/common.sh"
R="$M/.runtime"
mkdir -p "$R"
exec > "$R/post-fs-data.log" 2>&1
rm -f "$R/refuse" "$R/refuse.boot" "$R/mount.boot"
touch "$M/skip_mount" || exit 1
P=$(preinit_dir)
if ! is_prepared; then
    echo "SKIP $(cat "$P/skip" 2>/dev/null)"
    exit 0
fi
refuse() {
    echo "$1" > "$R/refuse"
    boot_id > "$R/refuse.boot"
    echo "REFUSE $1"
    exit 0
}
problem=$(hybrid_problem)
[ -z "$problem" ] || refuse "$problem"
# 文件标签决定杜比进程能否读取，每次加载前重设一遍
tab=$(printf '\t')
n=0
while IFS="$tab" read -r source target size label; do
    [ -f "$M/$source" ] && [ ! -L "$M/$source" ] &&
        chcon "$label" "$M/$source" || refuse "无法准备模块文件：$source"
    n=$((n+1))
done < "$M/files.tsv"
[ "$n" -gt 0 ] || refuse '文件清单为空'
boot_id > "$R/mount.boot" && rm -f "$M/skip_mount" || refuse '无法允许挂载'
echo "LOAD files=$n"
