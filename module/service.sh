#!/system/bin/sh
MODDIR=${0%/*}
LOG=/data/local/tmp/pixel6-drivers.log
TARGET_KVER="6.1.162-android14-11-g9dd05ae3a1de-ab16261587"

log() { echo "[$(date '+%H:%M:%S')] $*" >> "$LOG"; }

echo "=== Pixel 6 BT500/AC56 Drivers Boot $(date) ===" > "$LOG"

w=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $w -lt 60 ]; do
  sleep 1; w=$((w+1))
done
sleep 3

KVER="$(uname -r)"
if [ "$KVER" != "$TARGET_KVER" ]; then
  log "SKIP: kernel mismatch (running=$KVER, expected=$TARGET_KVER)"
  exit 0
fi

w=0
while [ $w -lt 30 ]; do
  [ -d /sys/module/bluetooth ] && [ -d /sys/module/cfg80211 ] && break
  sleep 1; w=$((w+1))
done

load_mod() {
  name="$1"
  path="$2"
  if [ -d "/sys/module/$name" ]; then
    log "OK: $name already loaded"
    return 0
  fi
  if insmod "$path" >> "$LOG" 2>&1; then
    log "OK: loaded $name"
    return 0
  else
    log "ERR: failed to load $name from $path"
    return 1
  fi
}

load_mod rfkill /vendor_dlkm/lib/modules/rfkill.ko
load_mod bluetooth /vendor_dlkm/lib/modules/bluetooth.ko
load_mod btbcm /vendor_dlkm/lib/modules/btbcm.ko
load_mod btintel "$MODDIR/drivers/btintel.ko"
load_mod btrtl "$MODDIR/drivers/btrtl.ko"
load_mod btusb "$MODDIR/drivers/btusb.ko"
load_mod cfg80211 /vendor_dlkm/lib/modules/cfg80211.ko
load_mod 8812au "$MODDIR/drivers/8812au.ko"

log "Done. Loaded modules:"
lsmod | grep -iE "^(btusb|btrtl|btintel|8812au) " >> "$LOG" 2>&1 || true
