# LineageOS 17.1 (Android 10) for the Motorola RAZR i XT890 ("smi")

Fixes that make LineageOS 17.1 boot and work in daily use on the Motorola RAZR i
(Intel Atom Z2480 "Medfield", x86 32-bit, PowerVR SGX540, kernel 3.0):
WLAN, graphics, camera, ADB, suspend, brightness.

> **No warranty.** Flash at your own risk and make a full backup first.
> The patches come from a working device; a complete rebuild from scratch following
> this guide has not been tested yet.

---

## Contents

| Path | Content | License |
|---|---|---|
| `patches/` | changes to LineageOS 17.1 projects, one `.patch` file per project | license of the modified file (see `NOTICE`) |
| `patches/device_motorola_smi.patch` | our changes to HazouPH's device tree (text only, no blobs) | Apache 2.0 |
| `apply-patches.sh` | applies all patches with one command (safe to re-run) | Apache 2.0 |
| `manifest/smi.xml` | local manifest: HazouPH's kernel, device tree (pinned) and vendor | Apache 2.0 |
| `scripts/` | build container and boot image tool for the Intel format | Apache 2.0 |

**Not included (proprietary – extract them from the stock firmware yourself):**
PowerVR/Intel graphics drivers, camera libraries, TI WLAN/BT/FM firmware, `bootstub`, Google apps.

Kernel: unmodified HazouPH kernel 3.0.101 – <https://github.com/HazouPH/android_kernel_motorola_smi>
(commit `5590f20e`, defconfig `i386_mfld_hazou_defconfig`). It is fetched by the manifest and
built inside the LineageOS tree.

---

## Fixes at a glance

| Project | Problem | Fix |
|---|---|---|
| `bionic` (linker) | old 32-bit PowerVR drivers (2012) contain text relocations and are rejected | allow text relocations on x86 again |
| `art` | kernel 3.0 has no `process_vm_readv` (3.2+) and no `memfd_create` → crashes | SafeCopy through a pipe; JIT code cache without memfd |
| `build/soong` | clang 9 fails with `-march=atom` ("ran out of registers") | adjusted CPU flags |
| `external/skia` | SGX540 uploads R8 textures incorrectly → garbled text | Alpha8 instead of R8 on PowerVR 54x |
| `frameworks/base` hwui | broken hardware bitmaps | CPU copy with the correct stride |
| `frameworks/base` SystemUI | GL wallpaper stays black; crash on the first battery event | Canvas wallpaper; null check |
| `frameworks/base` lights/power | brightness HAL fails silently; screen stays off after suspend | write directly to `/sys/class/backlight/psb-bl`; early-suspend path |
| `frameworks/base` platform.xml | kernel 3.0 sdcardfs has no runtime views | WRITE_EXTERNAL_STORAGE → group `sdcard_rw` |
| `frameworks/base` WebView | signature check | relaxed on userdebug builds |
| `frameworks/base` bootanimation | – | boot progress in percent (disable with `ro.ownandroid.bootanim_percent=false`) |
| `system/core` adb | kernel 3.0 has no FunctionFS | `/dev/android_adb` (f_adb) |
| `system/core` crash_dump | different SIGSTOP behaviour on 3.0 | adjusted |
| `system/hardware/interfaces` suspend | early suspend: "mem" turns the display off immediately | no suspend loop, PowerManager writes mem/on |
| `system/netd` | kernel 3.0 does not know `FRA_UID_RANGE` → no WLAN routing | root rule without UID, skip UID rules |
| `hardware/interfaces` power | static HAL module was freed → crash | do not free it |
| `hardware/intel/common/libwsbm` | `req.fd` unknown on 3.0 | ignore it |
| `hardware/ti/wpan` | ARM only | also build for x86 |
| `device/motorola/smi` | Android 10 / system-as-root, fstab, first-stage mount, WLAN without vendor HAL, camera, init | `device_motorola_smi.patch` |

---

## Building – step by step

Tested on Debian 13 with podman. Needs about 150 GB of disk space and 16 GB RAM (32 GB recommended).

### 1. Build environment (container, Ubuntu 20.04)
```bash
git clone https://github.com/MorrisBrProjects/xt890-lineage17
cd xt890-lineage17/scripts
podman build -t los17-build -f Containerfile .
mkdir -p ~/android/los17 ~/android/ccache
```
`scripts/inbuild.sh "<command>"` runs a command inside the container with the source tree at `/src`.

### 2. Get the sources
```bash
cd ~/android/los17
repo init -u https://github.com/LineageOS/android.git -b lineage-17.1 --depth=1
mkdir -p .repo/local_manifests
cp <this-repo>/manifest/smi.xml .repo/local_manifests/
repo sync -c -j4 --no-tags --no-clone-bundle
```
Manifest revision the patches were made against: `c7b3d4b65b79e2e0d6a891547ad138e1fcdafb56`
(lineage-17.1, android-10.0.0_r41).

### 3. Apply the patches
```bash
cd ~/android/los17
bash <this-repo>/apply-patches.sh
```
The script also applies our device tree patch to HazouPH's original tree
(<https://github.com/HazouPH/android_device_motorola_smi>, commit `d90b1cb`).

### 4. Extract the proprietary files yourself
From the stock firmware **9.8.2I-50** (or from your own device with `adb pull`):

| File | Destination in the tree |
|---|---|
| `/system/lib/libintelmetadatabuffer.so` | `device/motorola/smi/prebuilt/camera/` |
| `/system/etc/firmware/ti-connectivity/wl128x-fw-4-{sr,mr,plt}.bin` | `device/motorola/smi/prebuilt/wifi/` |
| `/system/etc/firmware/fm_rx_init_1283.2.bts`, `fmc_init_1283.2.bts` | `device/motorola/smi/prebuilt/wifi/` |
| `/system/etc/wifi/wl1271-nvs.bin`, `TQS.ini` | `device/motorola/smi/prebuilt/wifi/` |
| other blobs (PowerVR, Intel, audio …) | `vendor/motorola/smi` (fetched from HazouPH via the manifest) |

### 5. Build
```bash
scripts/inbuild.sh "source build/envsetup.sh && lunch lineage_smi-userdebug && m -j8 bootimage systemimage"
```
Output: `out/target/product/smi/` (`kernel`, `ramdisk.img`, `system.img`).

### 6. Boot image in Intel format
The XT890 does not use an Android boot.img but the Medfield layout
(`cmdline | sizes | bootstub | bzImage | ramdisk`). Cut the `bootstub` (4 KiB at offset 0x1000)
out of the **stock boot.img**:
```bash
dd if=boot-stock.img of=scripts/bootstub bs=4096 skip=1 count=1
scripts/mkmfld.sh out/target/product/smi/kernel out/target/product/smi/ramdisk.img boot.img
```

---

## Problems and solutions (how the device was brought up)

In the order they appeared during the first boots – if you get stuck, the cause is usually here.

| Symptom | Cause | Fix |
|---|---|---|
| `system` flashed with fastboot → partition empty/broken | the bootloader erases the partition again for **every** sparse chunk | never flash system with fastboot; expose it as USB storage from a recovery and write it with `dd`, verify with `cmp` |
| phone drops back to **fastboot** after ~2.5 s (boot loop) | Android 10 looks for the fstab in the boot ramdisk, finds none, does not mount `/system` | own first-stage ramdisk with fstab (`first_stage_mount`, `by-name/system`), system-as-root (device tree) |
| graphics do not start, drivers rejected | PowerVR SGX blobs from 2012 contain text relocations | linker patch (`bionic`) |
| hwcomposer/graphics abort | `libwsbm` uses `req.fd`, unknown to kernel 3.0 | `libwsbm` patch |
| `system_server` crash loop (reboot after boot animation) | power HAL wrapper `delete`s a static driver structure | `hardware/interfaces` patch |
| more `system_server` crashes | JIT needs RWX memory or `memfd_create` (missing in 3.0) | `art` patch |
| watchdog reboots the device | `/sbin/watchdogd` does not exist with system-as-root | path `/system/bin` (device tree) |
| crash reports missing / hanging | `crash_dump` expects newer SIGSTOP behaviour | `system/core` patch |
| ADB "offline" | kernel 3.0 has no FunctionFS | adbd via `/dev/android_adb` (`system/core` patch) |
| screen stays black after suspend | early suspend: "mem" turns the display off immediately | `system/hardware/interfaces` patch |
| garbled text | SGX540 uploads R8 textures incorrectly | `external/skia` patch |
| black wallpaper | GL wallpaper does not work on SGX540 | SystemUI patch (Canvas) |
| WLAN connected but no internet | kernel 3.0 does not know `FRA_UID_RANGE` | `system/netd` patch |
| power off with USB cable → reboots | kernel does a cold boot into charger mode that Android 10 does not detect | set kernel flag `force_shutdown_occured` on shutdown (device tree); no charging icon while off |
| ADB shell hangs on the PC | adb's libusb backend | `ADB_LIBUSB=0 adb …` |
| device does not boot after `adb push` | system partition almost full: a file that does not fit is **gone** afterwards (e.g. libhwui) | check free space first, compare checksums after pushing |

**Boot logs:** a recovery that exposes `cache` (mmcblk0p14) as USB storage, together with `bootlog.sh`
(writes dmesg/logcat/last_kmsg to `/cache/bootlog`), helps while ADB is not working yet.

---

## Flashing (important!)

- **Never write `system` with `fastboot flash`** – the bootloader erases the partition for every sparse chunk.
  Use a recovery that exposes the system partition (`mmcblk0p16`) as USB storage
  and write the image with `dd` (`bs=4M conv=fsync`), then verify with `cmp`.
- `boot`: `fastboot flash boot boot.img`.
- Never touch the `pds`, `cid`, `bos`, `ifwi` or `gpt` partitions without a verified backup.
- On Linux, start ADB with `ADB_LIBUSB=0`, otherwise the shell hangs.

---

## License

Apache License 2.0 – see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE).
Patches keep the license of the files they modify. No proprietary files are distributed.

## Credits
HazouPH (kernel, device tree, vendor), the LineageOS team and all earlier smi developers.
