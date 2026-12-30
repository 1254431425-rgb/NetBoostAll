#!/system/bin/sh
# 读取系统当前生效名单（页面开关状态），与模块写入的名单对齐
# 系统服务接口 getLinkTurboWhiteList 返回的就是页面上开关为「开」的应用
MODDIR="${0%/*}/.."
MODDIR=$(cd "$MODDIR" && pwd)
LOG="/data/adb/netboost_all.log"
BUSYBOX=/data/adb/ksu/bin/busybox
TMP="${TMPDIR:-/data/local/tmp}/nb_sla_$$"
KEY="cloud_networkboost_whitelist"

log(){ echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }

# 取系统当前生效名单（uid 列表）
get_active_uids(){
  service call xiaomi.SLAService 4 2>/dev/null \
    | "$BUSYBOX" grep '^0x' \
    | "$BUSYBOX" awk '{for(i=2;i<=5;i++){h=$i; printf "%s%s%s%s", substr(h,7,2), substr(h,5,2), substr(h,3,2), substr(h,1,2)}}' \
    | "$BUSYBOX" xxd -r -p \
    | "$BUSYBOX" tr -d '\0' \
    | "$BUSYBOX" tr -c '0-9' '\n' \
    | "$BUSYBOX" grep -E '^[0-9]{5}$' \
    | sort -u
}

# uid → 包名
uid2pkg(){
  _p=$(pm list packages -U 2>/dev/null | "$BUSYBOX" grep -E "uid:$1\$" | head -1 | sed "s/^package://;s/ uid:.*//")
  echo "$_p"
}

ACTIVE=$(get_active_uids)
[ -z "$ACTIVE" ] && { log "sla_respect: 取不到系统名单，跳过"; exit 0; }

# 把生效 uid 转成包名集合
ACTIVE_PKGS=""
for u in $ACTIVE; do
  p=$(uid2pkg "$u")
  [ -n "$p" ] && ACTIVE_PKGS="$ACTIVE_PKGS $p"
done

# 模块名单里剔除系统已关闭的项，保留系统开启的
CUR=$(settings get system $KEY 2>/dev/null)
NEW=""
KEEP=0; DROP=0
for p in $(echo "$CUR" | tr ',' '\n'); do
  [ -z "$p" ] && continue
  case " $ACTIVE_PKGS " in
    *" $p "*) NEW="$NEW,$p"; KEEP=$((KEEP+1)) ;;
    *) DROP=$((DROP+1)) ;;
  esac
done
# 系统开启但模块名单里没有的，补进去
for p in $ACTIVE_PKGS; do
  case ",$NEW," in *",$p,"*) ;; *) NEW="$NEW,$p"; KEEP=$((KEEP+1)) ;; esac
done
NEW="${NEW#,}"

if [ "$NEW" != "$CUR" ]; then
  settings put system $KEY "$NEW"
  log "sla_respect: 对齐完成 保留/补回 $KEEP 项，剔除 $DROP 项"
else
  log "sla_respect: 已一致"
fi
