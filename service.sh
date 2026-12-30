#!/system/bin/sh
# service.sh - 开机全量同步 + 启动事件驱动监听
MODDIR=${0%/*}
LOG="/data/adb/netboost_all.log"

sh "$MODDIR/scripts/netboost_all.sh" watch_stop >/dev/null 2>&1

sleep 45

i=0
while [ "$i" -lt 5 ]; do
  if sh "$MODDIR/scripts/netboost_all.sh" apply >> "$LOG" 2>&1; then
    break
  fi
  i=$((i+1))
  sleep 20
done

echo "$(date '+%Y-%m-%d %H:%M:%S') boot sync done" >> "$LOG"

sh "$MODDIR/scripts/netboost_all.sh" watch_start >> "$LOG" 2>&1
