#!/usr/bin/env bash
# Assemble the flashable Magisk ZIP from module/ plus the modules built by build.sh.
# Usage: scripts/package.sh [modules-dir]   (default: build/modules)
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
MODS=${1:-"$REPO/build/modules"}
STAGE="$REPO/build/magisk-stage"
DIST="$REPO/dist"
ZIP_NAME="Pixel6-BT500-AC56-Drivers-CP3A.zip"

for ko in btintel.ko btrtl.ko btusb.ko 8812au.ko; do
  [ -f "$MODS/$ko" ] || { echo "Missing $MODS/$ko. Run scripts/build.sh first." >&2; exit 1; }
done
for fw in rtl8761b_fw.bin rtl8761b_config.bin rtl8761bu_fw.bin rtl8761bu_config.bin; do
  [ -f "$REPO/module/system/vendor/firmware/rtl_bt/$fw" ] || { echo "Missing firmware $fw" >&2; exit 1; }
done

rm -rf "$STAGE"
mkdir -p "$STAGE" "$DIST"
cp -r "$REPO/module/." "$STAGE/"
cp "$MODS"/btintel.ko "$MODS"/btrtl.ko "$MODS"/btusb.ko "$MODS"/8812au.ko "$STAGE/drivers/"
chmod 0755 "$STAGE/service.sh" "$STAGE/action.sh" "$STAGE/META-INF/com/google/android/update-binary"

rm -f "$DIST/$ZIP_NAME"
(cd "$STAGE" && zip -qr -X "$DIST/$ZIP_NAME" . -x "drivers/.gitkeep")
(cd "$DIST" && sha256sum "$ZIP_NAME" > "$ZIP_NAME.sha256")
echo "Created $DIST/$ZIP_NAME"
unzip -l "$DIST/$ZIP_NAME"
