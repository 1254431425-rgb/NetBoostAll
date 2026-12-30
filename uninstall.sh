#!/system/bin/sh
# uninstall.sh - 卸载时还原白名单
BACKUP="$MODPATH/backup/original.txt"

if [ -f "$BACKUP" ]; then
  ORIG=$(cat "$BACKUP")
  settings put system cloud_networkboost_whitelist "$ORIG" >/dev/null 2>&1
  echo "已还原原始白名单: $(echo "$ORIG" | tr ',' '\n' | grep -c .) 项"
else
  echo "无备份，保留当前白名单"
fi

am force-stop com.xiaomi.app.toolbox >/dev/null 2>&1
