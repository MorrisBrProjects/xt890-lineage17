#!/bin/bash
# Packs ramdisk/ + bzImage in the Intel Medfield format (cmdline | sizes | bootstub | kernel | ramdisk)
set -euo pipefail
cd "$(dirname "$0")"
out=${1:-boot_root.img}
(cd ramdisk && find . | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet | gzip -9n) > ramdisk_root.gz
ks=$(stat -c%s bzImage); rs=$(stat -c%s ramdisk_root.gz)
{ cat cmdline
  python3 -I -c "import struct,sys;sys.stdout.buffer.write(struct.pack('<II',$ks,$rs)+b'\0'*3064)"
  cat bootstub bzImage ramdisk_root.gz; } > "$out"
echo "$out: kernel=$ks ramdisk=$rs"
