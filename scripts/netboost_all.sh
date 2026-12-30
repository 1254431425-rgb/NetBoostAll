#!/system/bin/sh
# NetBoost All Apps - 主脚本
# key: cloud_networkboost_whitelist (namespace: system)
MODDIR="${0%/*}/.."
MODDIR=$(cd "$MODDIR" && pwd)
BACKUP_DIR="$MODDIR/backup"
LOG_FILE="/data/adb/netboost_all.log"
SEEN_FILE="$MODDIR/seen.txt"
BUSYBOX=/data/adb/ksu/bin/busybox
WATCH_DIR=/data/app
RESYNC_INTERVAL=1800
WATCH_PIDFILE="$MODDIR/watch.pid"

KEY="cloud_networkboost_whitelist"
NS="system"
EXCLUDE="com.android.providers.downloads,com.android.providers.downloads.ui,com.xiaomi.app.toolbox,com.android.systemui,com.android.shell,com.android.settings"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG_FILE"; }

is_excluded() {
  case ",$EXCLUDE," in *",$1,"*) return 0 ;; esac
  return 1
}

read_current() { settings get "$NS" "$KEY" 2>/dev/null; }
write_whitelist() { settings put "$NS" "$KEY" "$1" >/dev/null 2>&1; }

collect_packages() {
  if [ "$1" = "all" ]; then
    pm list packages 2>/dev/null | cut -d: -f2
  else
    pm list packages -3 2>/dev/null | cut -d: -f2
  fi
}

append_packages() {
  _new="$1"
  [ -z "$_new" ] && return 0
  _cur=$(read_current)
  _out="$_cur"
  _added=0
  for p in $_new; do
    [ -z "$p" ] && continue
    is_excluded "$p" && continue
    case ",$_out," in *",$p,"*) continue ;; esac
    _out="$_out,$p"
    _added=$((_added+1))
  done
  _out="${_out#,}"
  if [ "$_added" -gt 0 ]; then
    write_whitelist "$_out"
    log "added $_added pkg(s):$_new"
  fi
  return 0
}

build_list() {
  _current="$1"; _mode="$2"; _out=""
  OLDIFS=$IFS; IFS=','
  for p in $_current; do
    [ -z "$p" ] && continue
    is_excluded "$p" && continue
    case ",$_out," in *",$p,"*) continue ;; esac
    _out="$_out,$p"
  done
  IFS=$OLDIFS
  for p in $(collect_packages "$_mode" | sort -u); do
    [ -z "$p" ] && continue
    is_excluded "$p" && continue
    case ",$_out," in *",$p,"*) continue ;; esac
    _out="$_out,$p"
  done
  echo "${_out#,}"
}

do_backup() {
  mkdir -p "$BACKUP_DIR"
  if [ ! -f "$BACKUP_DIR/original.txt" ]; then
    read_current > "$BACKUP_DIR/original.txt"
    log "backup saved"
  fi
}

main() {
  _mode="$1"
  CURRENT=$(read_current)
  NEW_LIST=$(build_list "$CURRENT" "$_mode")
  COUNT=$(echo "$NEW_LIST" | tr ',' '\n' | grep -c .)
  write_whitelist "$NEW_LIST"
  RC=$?
  VERIFY=$(read_current)
  VCOUNT=$(echo "$VERIFY" | tr ',' '\n' | grep -c .)
  log "mode=$_mode rc=$RC target=$COUNT readback=$VCOUNT"
  if [ "$RC" = "0" ] && [ "$VCOUNT" -ge "$COUNT" ]; then
    am force-stop com.xiaomi.app.toolbox >/dev/null 2>&1
    log "APPLY OK entries=$VCOUNT"
    collect_packages "$_mode" | sort -u > "$SEEN_FILE" 2>/dev/null
    return 0
  fi
  log "APPLY MISMATCH rc=$RC"
  return 1
}

wait_ready() {
  _n=0
  while [ "$_n" -lt 30 ]; do
    if settings get "$NS" "$KEY" >/dev/null 2>&1 && pm list packages >/dev/null 2>&1; then
      return 0
    fi
    sleep 2; _n=$((_n+1))
  done
  return 1
}

sync_new() {
  touch "$SEEN_FILE"
  CUR=$(collect_packages user | sort -u)
  NEW=""
  for p in $CUR; do
    [ -z "$p" ] && continue
    is_excluded "$p" && continue
    grep -qxF "$p" "$SEEN_FILE" 2>/dev/null || NEW="$NEW $p"
  done
  if [ -n "$NEW" ]; then
    append_packages "$NEW"
    for p in $NEW; do
      grep -qxF "$p" "$SEEN_FILE" 2>/dev/null || echo "$p" >> "$SEEN_FILE"
    done
  fi
}

watch_loop() {
  touch "$SEEN_FILE"
  echo -1000 > /proc/self/oom_score_adj 2>/dev/null
  echo $$ > "$WATCH_PIDFILE"
  log "watch: inotify on $WATCH_DIR, resync ${RESYNC_INTERVAL}s"
  (
    while true; do
      sleep "$RESYNC_INTERVAL"
      sync_new
    done
  ) &
  while true; do
    "$BUSYBOX" inotifyd "$MODDIR/scripts/on_app_event.sh" "$WATCH_DIR":n >> "$LOG_FILE" 2>&1
    log "watch: inotifyd exited, restart"
    sleep 5
  done
}

watch_start() {
  if [ -f "$WATCH_PIDFILE" ] && kill -0 "$(cat "$WATCH_PIDFILE")" 2>/dev/null; then
    echo "already running pid=$(cat "$WATCH_PIDFILE")"
    return 0
  fi
  nohup setsid sh "$0" watch >/dev/null 2>&1 < /dev/null &
  sleep 1
  echo "started pid=$(cat "$WATCH_PIDFILE" 2>/dev/null)"
}

watch_stop() {
  if [ -f "$WATCH_PIDFILE" ]; then
    PID=$(cat "$WATCH_PIDFILE")
    kill "$PID" 2>/dev/null
    pkill -P "$PID" 2>/dev/null
    rm -f "$WATCH_PIDFILE"
  fi
  pkill -f "netboost_all.sh watch" 2>/dev/null
  echo "stopped"
}

watch_status() {
  if [ -f "$WATCH_PIDFILE" ] && kill -0 "$(cat "$WATCH_PIDFILE")" 2>/dev/null; then
    echo "running"
  else
    echo "stopped"
  fi
}

status_json() {
  ENTRIES=$(read_current | tr ',' '\n' | grep -c .)
  WS=$(watch_status)
  printf '{"entries":%s,"watch":"%s"}\n' "$ENTRIES" "$WS"
}

case "$1" in
  apply)
    MODE="${2:-user}"
    if wait_ready; then do_backup; main "$MODE"; else log "not ready"; exit 1; fi
    sh "$MODDIR/scripts/sla_whitelist.sh" 2>/dev/null
    sh "$MODDIR/scripts/sla_respect.sh" 2>/dev/null
    ;;
  sync_new)
    if wait_ready; then sync_new; fi
    sh "$MODDIR/scripts/sla_whitelist.sh" 2>/dev/null
    sh "$MODDIR/scripts/sla_respect.sh" 2>/dev/null
    ;;
  watch)
    if wait_ready; then do_backup; watch_loop; else log "not ready"; exit 1; fi
    ;;
  watch_start) watch_start ;;
  watch_stop) watch_stop ;;
  status_json) status_json ;;
  apps)
    cat "$MODDIR/appcache.tsv" 2>/dev/null
    ;;
  traffic)
    "$BUSYBOX" base64 /data/system/SlaBase.db 2>/dev/null | tr -d '\n'
    ;;
  showall)
    sh "$MODDIR/scripts/sla_whitelist.sh" 2>/dev/null
    ;;
  align)
    sh "$MODDIR/scripts/sla_respect.sh" 2>/dev/null
    ;;
  list) read_current | tr ',' '\n' ;;
  restore)
    if [ -f "$BACKUP_DIR/original.txt" ]; then
      settings put "$NS" "$KEY" "$(cat "$BACKUP_DIR/original.txt")" >/dev/null 2>&1
      log "restored"
      echo "restored: $(read_current | tr ',' '\n' | grep -c .) entries"
    else
      echo "no backup"; exit 1
    fi
    ;;
  status)
    echo "entries: $(read_current | tr ',' '\n' | grep -c .)"
    echo "watch: $(watch_status)"
    ;;
  *)
    echo "usage: $0 {apply [user|all]|sync_new|watch|watch_start|watch_stop|status_json|list|restore|status}"
    ;;
esac
