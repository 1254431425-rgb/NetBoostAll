#!/system/bin/sh
# customize.sh - 安装期脚本
SKIPUNZIP=0

ui_print "==========================================="
ui_print " NetBoost All Apps"
ui_print " 把所有应用加入网络加速白名单"
ui_print " key: cloud_networkboost_whitelist (system)"
ui_print "==========================================="

# 备份原始白名单（仅首次）
ORIG=$(settings get system cloud_networkboost_whitelist 2>/dev/null)
if [ -z "$ORIG" ]; then
  ui_print "! 无法读取当前白名单"
else
  mkdir -p "$MODPATH/backup"
  echo "$ORIG" > "$MODPATH/backup/original.txt"
  ui_print "- 已备份原始白名单: $(echo "$ORIG" | tr ',' '\n' | grep -c .) 项"
fi

# 赋予脚本权限
set_perm_recursive "$MODPATH" 0 0 0755 0644
ui_print "- 安装完成，重启后自动生效"

# 安装结束立即执行一次
ui_print "- 正在立即执行一次..."
sh "$MODPATH/scripts/netboost_all.sh" apply
