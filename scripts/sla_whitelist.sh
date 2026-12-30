#!/system/bin/sh
# 把全部应用追加进系统「默认名单」设置项 cloud_sla_whitelist_v2
# 该设置项决定系统设置里那个白名单页面显示哪些应用
MODDIR="${0%/*}/.."
MODDIR=$(cd "$MODDIR" && pwd)
LOG="/data/adb/netboost_all.log"
KEY="cloud_sla_whitelist_v2"
EXCLUDE="com.android.shell,com.android.systemui,com.xiaomi.app.toolbox"

log(){ echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }
is_ex(){ case ",$EXCLUDE," in *",$1,"*) return 0;; esac; return 1; }

CUR=$(settings get system $KEY 2>/dev/null)
[ "$CUR" = "null" ] && CUR=""
OUT="$CUR"
ADD=0
for p in $(pm list packages -3 2>/dev/null | cut -d: -f2 | sort -u); do
  [ -z "$p" ] && continue
  is_ex "$p" && continue
  case ",$OUT," in *",$p,"*) continue;; esac
  OUT="$OUT,$p"; ADD=$((ADD+1))
done
OUT="${OUT#,}"
if [ "$ADD" -gt 0 ]; then
  settings put system $KEY "$OUT"
  log "sla_whitelist: added $ADD pkg(s), total $(echo "$OUT" | tr ',' '\n' | grep -c .)"
fi
