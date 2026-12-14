# LineageOS 17.1 (Android 10) für Motorola RAZR i XT890 („smi“)

Fixes, mit denen LineageOS 17.1 auf dem Motorola RAZR i (Intel Atom Z2480 „Medfield“, x86 32 Bit,
PowerVR SGX540, Kernel 3.0) startet und im Alltag läuft: WLAN, Grafik, Kamera, ADB, Standby, Helligkeit.

*English summary: patches that make LineageOS 17.1 boot and work on the Motorola RAZR i XT890 with its
stock-era 3.0 kernel. No proprietary files are included – you extract them from your own device/firmware.*

> **Keine Garantie.** Flashen auf eigenes Risiko. Vorher ein vollständiges Backup machen.
> Die Patches stammen aus einem laufenden Gerät; ein kompletter Neuaufbau nach dieser Anleitung wurde noch nicht durchgespielt.

---

## Was ist enthalten

| Ordner | Inhalt | Lizenz |
|---|---|---|
| `patches/` | Änderungen an LineageOS-17.1-Projekten (je Projekt eine `.patch`-Datei) | wie das jeweilige Projekt (meist Apache 2.0) |
| `patches-anwenden.sh` | wendet alle Patches mit einem Befehl an (mehrfach ausführbar) | MIT |
| `scripts/` | Bauumgebung (Container) und Boot-Image-Werkzeug für das Intel-Format | MIT (siehe unten) |
| `patches/device_motorola_smi.patch` | unsere Änderungen am Device Tree von HazouPH (nur Text, keine Blobs) | Apache 2.0 (unsere Änderungen) |
| `manifest/smi.xml` | lokales Manifest: Kernel-Fork, HazouPHs Device Tree (fester Stand) und vendor | – |

**Nicht enthalten (proprietär, bitte selbst aus der Original-Firmware holen):**
PowerVR-/Intel-Grafiktreiber, Kamera-Bibliotheken, TI-WLAN/BT/FM-Firmware, `bootstub`, Google-Apps.

Kernel: unveränderter HazouPH-Kernel 3.0.101 – <https://github.com/HazouPH/android_kernel_motorola_smi>
(Commit `5590f20e`, defconfig `i386_mfld_hazou_defconfig`); wird über das Manifest geholt und im LineageOS-Baum mitgebaut.

---

## Die Fixes im Überblick

| Projekt | Problem | Lösung |
|---|---|---|
| `bionic` (Linker) | alte 32-Bit-PowerVR-Treiber (2012) haben Text-Relocations → werden abgelehnt | Text-Relocations für x86 wieder erlauben |
| `art` | Kernel 3.0 hat kein `process_vm_readv` (ab 3.2) und kein `memfd_create` → Absturz | SafeCopy über Pipe; JIT-Code-Cache ohne memfd |
| `build/soong` | clang 9 bricht mit `-march=atom` ab („ran out of registers“) | angepasste CPU-Flags |
| `external/skia` | SGX540 lädt R8-Texturen fehlerhaft → zerstückelte Schrift | Alpha8 statt R8 auf PowerVR 54x |
| `frameworks/base` hwui | Hardware-Bitmaps kaputt | CPU-Kopie mit korrektem Stride |
| `frameworks/base` SystemUI | GL-Hintergrundbild bleibt schwarz; Absturz beim ersten Akku-Ereignis | Hintergrund per Canvas; Nullprüfung |
| `frameworks/base` Lights/Power | Helligkeits-HAL fällt still aus; Bildschirm bleibt nach Standby aus | direkt nach `/sys/class/backlight/psb-bl`; Early-Suspend-Weg |
| `frameworks/base` platform.xml | sdcardfs von Kernel 3.0 kennt keine Laufzeit-Ansichten | WRITE_EXTERNAL_STORAGE → Gruppe `sdcard_rw` |
| `frameworks/base` WebView | Signaturprüfung | auf userdebug gelockert |
| `frameworks/base` bootanimation | – | Startfortschritt in Prozent (abschaltbar: `ro.ownandroid.bootanim_percent=false`) |
| `system/core` adb | Kernel 3.0 hat kein FunctionFS | `/dev/android_adb` (f_adb) |
| `system/core` crash_dump | SIGSTOP-Verhalten unter 3.0 | angepasst |
| `system/hardware/interfaces` suspend | Early Suspend: „mem“ schaltet Display sofort ab | Suspend-Schleife aus, PowerManager schreibt mem/on |
| `system/netd` | Kernel 3.0 kennt `FRA_UID_RANGE` nicht → kein WLAN-Routing | Root-Regel ohne UID, UID-Regeln auslassen |
| `hardware/interfaces` power | statisches HAL-Modul wurde freigegeben → Absturz | nicht freigeben |
| `hardware/intel/common/libwsbm` | `req.fd` unbekannt in 3.0 | ignorieren |
| `hardware/ti/wpan` | nur ARM | auch für x86 bauen |
| `device/motorola/smi` | Android 10 / System-as-root, fstab, First-Stage-Mount, WLAN ohne Hersteller-HAL, Kamera, init | `device_motorola_smi.patch` |

---

## Bauen – Schritt für Schritt

Getestet auf Debian 13 mit podman. Benötigt ca. 150 GB Platz und 16 GB RAM (besser 32 GB).

### 1. Bauumgebung (Container, Ubuntu 20.04)
```bash
git clone https://github.com/MorrisBrProjects/xt890-lineage17
cd xt890-lineage17/scripts
podman build -t los17-build -f Containerfile .
mkdir -p ~/android/los17 ~/android/ccache
```
`scripts/inbuild.sh "<befehl>"` startet einen Befehl im Container mit dem Quellbaum unter `/src`.

### 2. Quellen holen
```bash
cd ~/android/los17
repo init -u https://github.com/LineageOS/android.git -b lineage-17.1 --depth=1
mkdir -p .repo/local_manifests
cp <dieses-repo>/manifest/smi.xml .repo/local_manifests/
repo sync -c -j4 --no-tags --no-clone-bundle
```
Stand, gegen den die Patches erstellt wurden: `c7b3d4b65b79e2e0d6a891547ad138e1fcdafb56` (lineage-17.1, android-10.0.0_r41).

### 3. Patches anwenden
```bash
cd ~/android/los17
bash <dieses-repo>/patches-anwenden.sh
```
Das Skript wendet auch unseren Device-Tree-Patch auf HazouPHs Original-Tree
(<https://github.com/HazouPH/android_device_motorola_smi>, Stand `d90b1cb`) an.

### 4. Proprietäre Dateien selbst holen
Aus der Original-Firmware **9.8.2I-50** (bzw. vom eigenen Gerät per `adb pull`):

| Datei | Ziel im Baum |
|---|---|
| `/system/lib/libintelmetadatabuffer.so` | `device/motorola/smi/prebuilt/camera/` |
| `/system/etc/firmware/ti-connectivity/wl128x-fw-4-{sr,mr,plt}.bin` | `device/motorola/smi/prebuilt/wifi/` |
| `/system/etc/firmware/fm_rx_init_1283.2.bts`, `fmc_init_1283.2.bts` | `device/motorola/smi/prebuilt/wifi/` |
| `/system/etc/wifi/wl1271-nvs.bin`, `TQS.ini` | `device/motorola/smi/prebuilt/wifi/` |
| übrige Blobs (PowerVR, Intel, Audio …) | `vendor/motorola/smi` (kommt über das Manifest von HazouPH) |

### 5. Bauen
```bash
scripts/inbuild.sh "source build/envsetup.sh && lunch lineage_smi-userdebug && m -j8 bootimage systemimage"
```
Ergebnis: `out/target/product/smi/` (`kernel`, `ramdisk.img`, `system.img`).

### 6. Boot-Image im Intel-Format
Das XT890 erwartet kein Android-boot.img, sondern das Medfield-Format
(`cmdline | Größen | bootstub | bzImage | ramdisk`). Den `bootstub` (4 KiB ab Offset 0x1000)
aus dem **Original-boot.img** ausschneiden:
```bash
dd if=boot-original.img of=scripts/bootstub bs=4096 skip=1 count=1
scripts/mkmfld.sh out/target/product/smi/kernel out/target/product/smi/ramdisk.img boot.img
```

---

## Probleme und Lösungen (so kam das Gerät zum Laufen)

Reihenfolge wie beim ersten Hochfahren – wer hängen bleibt, findet hier meist die Ursache.

| Symptom | Ursache | Lösung |
|---|---|---|
| `system` per fastboot geflasht → Partition leer/kaputt | Bootloader löscht die Partition bei **jedem** Sparse-Teil neu | system nie per fastboot; über ein Recovery als USB-Laufwerk mit `dd` schreiben, mit `cmp` prüfen |
| Handy fällt nach ca. 2,5 s zurück in **Fastboot** (Boot-Schleife) | Android 10 sucht die fstab im Boot-Ramdisk, findet keine, hängt `/system` nicht ein | eigenes First-Stage-Ramdisk mit fstab (`first_stage_mount`, `by-name/system`), System-as-root (im Device Tree) |
| Grafik startet nicht, Treiber werden abgelehnt | PowerVR-SGX-Blobs von 2012 enthalten Text-Relocations | Linker-Patch (`bionic`) |
| hwcomposer/Grafik bricht ab | `libwsbm` nutzt `req.fd`, das Kernel 3.0 nicht kennt | `libwsbm`-Patch |
| `system_server` stürzt in Schleife ab (Neustart nach Bootanimation) | Power-HAL-Wrapper gibt statische Treiberstruktur mit `delete` frei | `hardware/interfaces`-Patch |
| weitere `system_server`-Abstürze | JIT braucht RWX-Speicher bzw. `memfd_create` (fehlt in 3.0) | `art`-Patch |
| Watchdog startet Gerät neu | Pfad `/sbin/watchdogd` existiert bei System-as-root nicht | Pfad `/system/bin` (Device Tree) |
| Absturzberichte fehlen / hängen | `crash_dump` erwartet neueres SIGSTOP-Verhalten | `system/core`-Patch |
| ADB „offline“ | Kernel 3.0 hat kein FunctionFS | adbd über `/dev/android_adb` (`system/core`-Patch) |
| Bildschirm bleibt nach Standby schwarz | Early Suspend: „mem“ schaltet Display sofort ab | `system/hardware/interfaces`-Patch |
| Schrift zerstückelt | SGX540 lädt R8-Texturen falsch | `external/skia`-Patch |
| Hintergrundbild schwarz | GL-Hintergrund läuft nicht auf SGX540 | SystemUI-Patch (Canvas) |
| WLAN verbunden, aber kein Internet | Kernel 3.0 kennt `FRA_UID_RANGE` nicht | `system/netd`-Patch |
| Ausschalten mit USB-Kabel → startet neu | Kernel macht Kaltstart für Lademodus, Android 10 erkennt ihn nicht | Kernel-Schalter `force_shutdown_occured` beim Ausschalten (Device Tree); kein Lade-Symbol im Aus-Zustand |
| ADB-Shell hängt am PC | libusb-Backend von adb | `ADB_LIBUSB=0 adb …` |
| Gerät startet nach `adb push` nicht mehr | system-Partition fast voll: passt eine Datei nicht, ist sie danach **weg** (z. B. libhwui) | vorher freien Platz prüfen, nach dem Push Prüfsumme vergleichen |

**Logs beim Starten:** Ein Recovery, das `cache` (mmcblk0p14) als USB-Laufwerk freigibt, plus `bootlog.sh`
(schreibt dmesg/logcat/last_kmsg nach `/cache/bootlog`) helfen, wenn ADB noch nicht läuft.

---

## Flashen (wichtig!)

- **`system` NIE per `fastboot flash` schreiben** – der Bootloader löscht die Partition bei jedem Sparse-Teil.
  Stattdessen ein Recovery verwenden, das die system-Partition (`mmcblk0p16`) als USB-Laufwerk freigibt,
  und das Image mit `dd` (`bs=4M conv=fsync`) schreiben, danach mit `cmp` prüfen.
- `boot` per `fastboot flash boot boot.img`.
- Partitionen `pds`, `cid`, `bos`, `ifwi`, `gpt` niemals ohne geprüftes Backup anfassen.
- Unter Linux ADB mit `ADB_LIBUSB=0` starten, sonst hängt die Shell.

---

## Lizenzen

- Patches gegen AOSP/LineageOS stehen unter der Lizenz des jeweiligen Projekts (überwiegend Apache 2.0;
  `bionic`/`art` Apache 2.0, `libwsbm` MIT/X11, `hardware/ti/wpan` Apache 2.0).
- Kernel (Fork): GPL-2.0.
- Eigene Skripte in `scripts/`: MIT.
- Es werden **keine** proprietären Dateien verteilt.

## Danksagung
HazouPH (Kernel, Device Tree, vendor), das LineageOS-Team und alle früheren smi-Entwickler.
