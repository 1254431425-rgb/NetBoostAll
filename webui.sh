#!/system/bin/sh
MODDIR=${0%/*}
exec sh "$MODDIR/scripts/netboost_all.sh" "$@"
