#!/bin/bash
# Builds a Medfield boot image (same layout as Motorola boot_signed):
# 0x000 cmdline (1 KiB, NUL-terminated) | 0x400 u32 kernel_size, u32 ramdisk_size | 0x1000 bootstub | 0x2000 bzImage | ramdisk
# Usage: mkmfld.sh <bzImage> <ramdisk.gz> <output.img> ["cmdline"]
set -euo pipefail
k=$1; r=$2; out=$3
stub=${STUB:-$(dirname "$0")/bootstub}   # bootstub taken from the stock boot.img (see README)
cmd=${4:-"init=/init pci=noearly console=logk0 vmalloc=260046848 earlyprintk=nologger hsu_dma=7 kmemleak=off androidboot.bootmedia=sdcard androidboot.hardware=sc1 emmc_ipanic.ipanic_part_number=6 loglevel=4"}
[ ${#cmd} -lt 1024 ] || { echo "cmdline too long"; exit 1; }
ks=$(stat -c%s "$k"); rs=$(stat -c%s "$r")
max=11534336
python3 -I - "$cmd" "$ks" "$rs" "$stub" "$k" "$r" "$out" "$max" <<'PY'
import sys,struct
cmd,ks,rs,stub,k,r,out,mx=sys.argv[1:]
ks,rs,mx=int(ks),int(rs),int(mx)
b=cmd.encode().ljust(1024,b'\0')+struct.pack('<II',ks,rs).ljust(3072,b'\0')
s=open(stub,'rb').read(); assert len(s)==4096
b+=s+open(k,'rb').read()+open(r,'rb').read()
assert len(b)<=mx, "Image groesser als Partition"
open(out,'wb').write(b); print(out, len(b), "bytes")
PY
