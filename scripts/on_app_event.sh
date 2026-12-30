#!/system/bin/sh
# inotifyd 事件触发器：$1=事件 $2=目录 $3=子文件
# 仅在新目录创建时触发，防抖后做增量同步
MODDIR="${0%/*}/.."
MODDIR=$(cd "$MODDIR" && pwd)
sleep 3
sh "$MODDIR/scripts/netboost_all.sh" sync_new
