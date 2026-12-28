#!/usr/bin/env bash
# Build the kernel modules for the Pixel 6 BT500 / AC56 Magisk module.
#
# Required:
#   KERNEL_SRC  unpacked Android common kernel source at commit
#               9dd05ae3a1de70a3b231f48aee1f20aad654bd7b (see README)
#   CLANG_DIR   Google Android Clang prebuilt r487747c (directory containing bin/clang)
# Optional:
#   OUT_DIR     kernel build output directory (default: ./build/kernel-out)
#   JOBS        parallel jobs (default: nproc)
#
# Output: build/modules/{btintel,btrtl,btusb,8812au}.ko
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
: "${KERNEL_SRC:?Set KERNEL_SRC to the unpacked kernel source directory}"
: "${CLANG_DIR:?Set CLANG_DIR to the Android Clang r487747c directory}"
OUT_DIR=${OUT_DIR:-"$REPO/build/kernel-out"}
JOBS=${JOBS:-"$(nproc)"}
DRV="$REPO/build/rtl8812au"
MODS="$REPO/build/modules"

export PATH="$CLANG_DIR/bin:$PATH"
command -v clang >/dev/null || { echo "clang not found in $CLANG_DIR/bin" >&2; exit 1; }

kmake() {
  make -C "$KERNEL_SRC" O="$OUT_DIR" ARCH=arm64 LLVM=1 LLVM_IAS=1 HOSTCC=gcc HOSTCXX=g++ "$@"
}

echo "=== Prepare kernel output directory ==="
mkdir -p "$OUT_DIR"
cp "$REPO/config/kernel-build.config" "$OUT_DIR/.config"
kmake olddefconfig
kmake modules_prepare

echo "=== Build vmlinux (Module.symvers and BTF for exact symbol versions) ==="
kmake -j"$JOBS" vmlinux
cp "$OUT_DIR/vmlinux.symvers" "$OUT_DIR/Module.symvers"
REL=$(cat "$OUT_DIR/include/config/kernel.release")
echo "kernel.release: $REL"
if [ "$REL" != "6.1.162-android14-11-g9dd05ae3a1de-ab16261587" ]; then
  echo "WARNING: kernel.release differs from the target kernel; modules will not load on it." >&2
fi

echo "=== Build net/rfkill, net/bluetooth, drivers/bluetooth ==="
kmake -j"$JOBS" M=net/rfkill modules
kmake -j"$JOBS" M=net/bluetooth KBUILD_EXTRA_SYMBOLS="$OUT_DIR/net/rfkill/Module.symvers" modules
kmake -j"$JOBS" M=drivers/bluetooth KBUILD_EXTRA_SYMBOLS="$OUT_DIR/net/bluetooth/Module.symvers" modules

echo "=== Build net/wireless (cfg80211 symbol versions) ==="
# Built with an absolute M= path, as in the original build, so the objects and
# Module.symvers land in $KERNEL_SRC/net/wireless (an in-tree relative M= fails
# on cfg80211's trace.h include when building with O=).
kmake -j"$JOBS" M="$KERNEL_SRC/net/wireless" KBUILD_EXTRA_SYMBOLS="$OUT_DIR/net/rfkill/Module.symvers" modules

echo "=== Prepare and build rtl8812au ==="
rm -rf "$DRV"
mkdir -p "$DRV"
cp -r "$REPO/third_party/rtl8812au/." "$DRV/"
patch -p1 -d "$DRV" < "$REPO/patches/rtl8812au-pixelhunter.patch"
patch -p1 -d "$DRV" < "$REPO/patches/rtl8812au-gki-no-kernel-fileio.patch"

kmake -j"$JOBS" M="$DRV" \
  KBUILD_EXTRA_SYMBOLS="$KERNEL_SRC/net/wireless/Module.symvers" \
  CONFIG_88XXAU=m CONFIG_PLATFORM_I386_PC=n CONFIG_PLATFORM_ANDROID_ARM64=n \
  CONFIG_RTL8821A=n CONFIG_RTL8814A=n CONFIG_BR_EXT=n \
  USER_EXTRA_CFLAGS='-DCONFIG_LITTLE_ENDIAN -DCONFIG_IOCTL_CFG80211 -DRTW_USE_CFG80211_STA_EVENT -DPIXELHUNTER_CFG80211_PUNCT_BITMAP' \
  KCFLAGS=-Wno-error modules

echo "=== Collect modules ==="
mkdir -p "$MODS"
for ko in "$OUT_DIR/drivers/bluetooth/btintel.ko" "$OUT_DIR/drivers/bluetooth/btrtl.ko" \
          "$OUT_DIR/drivers/bluetooth/btusb.ko" "$DRV/8812au.ko"; do
  cp "$ko" "$MODS/"
  llvm-strip --strip-debug "$MODS/$(basename "$ko")"
done

ls -l "$MODS"
if command -v modinfo >/dev/null; then
  for ko in "$MODS"/*.ko; do
    echo "--- $(basename "$ko") ---"
    modinfo "$ko" | grep -E '^(vermagic|depends|license):' || true
  done
fi
echo "Next: scripts/package.sh"
