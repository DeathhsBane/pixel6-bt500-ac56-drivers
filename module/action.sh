#!/system/bin/sh
MODDIR=${0%/*}
echo "=== Pixel 6 BT500 & AC56 Driver Status ==="
echo "Kernel: $(uname -r)"
sh "$MODDIR/service.sh"
echo "--- Loaded driver modules ---"
lsmod | grep -iE "^(btusb|btrtl|btintel|8812au) " || echo "(none)"
echo "--- RTL BT Firmware ---"
ls -la /vendor/firmware/rtl_bt/ 2>/dev/null || echo "(not mounted)"
echo "--- Bluetooth HCI devices ---"
ls -la /sys/class/bluetooth/ 2>/dev/null || echo "(none)"
echo "--- 8812au Wi-Fi interfaces ---"
for net in /sys/class/net/*; do
  [ -e "$net" ] || continue
  owner=$(readlink -f "$net/device/driver/module" 2>/dev/null)
  [ "${owner##*/}" = "8812au" ] && echo "AC56 interface: ${net##*/}"
done
