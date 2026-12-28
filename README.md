# Pixel 6 BT500 and AC56 driver Magisk module

A Magisk module that adds USB Bluetooth and USB Wi-Fi driver support to a rooted Google Pixel 6 (oriole) running the stock Android 17 kernel:

```
6.1.162-android14-11-g9dd05ae3a1de-ab16261587
```

- ASUS BT500 (Realtek RTL8761BU) Bluetooth: loads the kernel's `btintel`, `btrtl` and `btusb` modules and supplies the RTL8761B/RTL8761BU Bluetooth firmware under `/vendor/firmware/rtl_bt/`.
- ASUS USB-AC56 (Realtek RTL8812AU, USB ID 0b05:17d2) Wi-Fi: loads the out-of-tree `8812au` driver from aircrack-ng/rtl8812au, built against the phone's `cfg80211`.

The module does not flash or replace the boot image or any kernel partition. It loads extra modules with `insmod` after boot, and it skips loading if the running kernel release string does not match the target above.

## Status and limitations

Please read this before installing.

- The modules are tied to one exact kernel build. Any OTA update that changes the kernel will stop them from loading. The boot script checks `uname -r` and does nothing on a different kernel.
- Requires a rooted Pixel 6 with Magisk. The installer is the standard Magisk module installer.
- BT500: Bluetooth driver support for the BT500 was added through this module. The Bluetooth interface number (for example `hci0` or `hci1`) can vary.
- AC56: Wi-Fi with the AC56 works with this module.
- The upstream rtl8812au driver implements monitor mode and injection on desktop Linux. That is not a recorded test result for this phone.
- Kernel file access helpers used by rtl8812au to read files from disk are stubbed out (see patches below), so driver options that load PHY or regulatory files from the filesystem will not work. The chip firmware is compiled into the driver.
- Loading unsigned or out-of-tree modules on a stock kernel depends on the kernel's module checks. Nothing here disables signature, CFI, or symbol-version checks, and no force-loading is used.

## Repository layout

```
module/                 Magisk module files (scripts, installer, firmware). Kernel modules are added at package time.
  module.prop
  customize.sh
  service.sh            Boot script: checks the kernel, then loads the modules
  action.sh             Magisk "Action" button: reloads and prints driver status
  META-INF/...          Unmodified Magisk module installer (Magisk v30.6)
  drivers/              Built .ko files go here (not stored in the repository)
  system/vendor/firmware/rtl_bt/   RTL8761B/RTL8761BU Bluetooth firmware
firmware/rtl_bt/        Same firmware files, for reference
third_party/rtl8812au/  aircrack-ng/rtl8812au source, commit 734485506a30d6237c2deaad666a19f8ca5379f2
patches/                Changes applied to rtl8812au before building
config/kernel-build.config  Kernel .config used for the module build
scripts/build.sh        Builds btintel.ko, btrtl.ko, btusb.ko and 8812au.ko
scripts/package.sh      Creates the flashable Magisk ZIP in dist/
LICENSES/               License texts
```

Prebuilt kernel modules are not included. Build them with the steps below.

## Patches to rtl8812au

1. `patches/rtl8812au-pixelhunter.patch`
   - Removes a GCC-only warning flag that Google's Clang does not accept.
   - Selects the cfg80211 channel-switch notification signature that Android's backported cfg80211 uses, through `PIXELHUNTER_CFG80211_PUNCT_BITMAP`.
   - Bounds the RF path count and checks buffer space when building radiotap headers.
2. `patches/rtl8812au-gki-no-kernel-fileio.patch`
   - Replaces the driver's internal file open/read/write helpers with stubs that return an error, because the stock kernel does not export `filp_open`, `kernel_read` and `kernel_write` to modules.

## Building

You need a Linux x86_64 host with `make`, `gcc`, `g++`, `bison`, `flex`, `bc`, `patch`, `zip`, and `pahole`.

1. Get the kernel source for the exact commit in the kernel release string:

   ```
   https://android.googlesource.com/kernel/common/+archive/9dd05ae3a1de70a3b231f48aee1f20aad654bd7b.tar.gz
   ```

   Unpack it and set `KERNEL_SRC` to that directory.

2. Get Google's Android Clang r487747c (Clang 17.0.2):

   ```
   https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/android14-release/clang-r487747c.tar.gz
   ```

   Unpack it and set `CLANG_DIR` to that directory.

3. Build and package:

   ```
   KERNEL_SRC=/path/to/kernel CLANG_DIR=/path/to/clang scripts/build.sh
   scripts/package.sh
   ```

   The kernel build config in `config/kernel-build.config` starts from the phone's kernel config and enables `CONFIG_BT_HCIBTUSB` and `CONFIG_CFG80211` as modules so that the Bluetooth USB drivers and the cfg80211 symbol versions can be built. Those helper builds are not shipped. The module uses the phone's own `bluetooth`, `btbcm`, `rfkill` and `cfg80211` modules from `/vendor_dlkm`.

   The vermagic of each built module should be:

   ```
   6.1.162-android14-11-g9dd05ae3a1de-ab16261587 SMP preempt mod_unload modversions aarch64
   ```

## Installing

1. Copy `dist/Pixel6-BT500-AC56-Drivers-CP3A.zip` to the phone.
2. In the Magisk app, open Modules, choose "Install from storage", and select the ZIP.
3. Reboot.
4. Connect the adapter through a USB-OTG adapter.
5. In Magisk, press Action on the module to see which driver modules are loaded and whether an AC56 interface exists.

To remove it, disable or uninstall the module in Magisk and reboot.

## How it loads

`service.sh` waits for boot to complete, exits if the kernel release does not match, waits for `bluetooth` and `cfg80211`, then loads `rfkill`, `bluetooth` and `btbcm` from `/vendor_dlkm/lib/modules/`, `btintel`, `btrtl` and `btusb` from the module, `cfg80211` from `/vendor_dlkm/lib/modules/`, and `8812au` from the module. It writes a log to `/data/local/tmp/pixel6-drivers.log`.

## Licenses

- `btintel`, `btrtl` and `btusb` are built from the Linux/Android kernel source and are GPL-2.0. See `LICENSES/GPL-2.0.txt` and `LICENSES/Linux-kernel-COPYING.txt`.
- rtl8812au is GPL-2.0. See `third_party/rtl8812au/LICENSE` and `LICENSES/rtl8812au-GPL-2.0.txt`.
- The RTL8761B/RTL8761BU Bluetooth firmware files are unmodified copies of the files in the linux-firmware project (`rtl_bt/`). They are redistributable in binary form, without modification, under `LICENSES/LICENCE.rtlwifi-firmware.txt`. Do not modify them.
- `module/META-INF/com/google/android/update-binary` is the unmodified Magisk module installer from Magisk v30.6, which is GPL-3.0. See `LICENSES/Magisk-GPL-3.0.txt`.
- The Magisk module scripts and build scripts in this repository are provided under GPL-2.0.

## Upstream sources

- Android common kernel: https://android.googlesource.com/kernel/common (commit 9dd05ae3a1de70a3b231f48aee1f20aad654bd7b)
- rtl8812au: https://github.com/aircrack-ng/rtl8812au (commit 734485506a30d6237c2deaad666a19f8ca5379f2)
- linux-firmware: https://gitlab.com/kernel-firmware/linux-firmware (`rtl_bt/`)
- Magisk: https://github.com/topjohnwu/Magisk (v30.6)
