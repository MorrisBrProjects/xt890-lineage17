#!/bin/bash
# Wendet alle XT890-Fixes auf einen frisch gesyncten LineageOS-17.1-Baum an.
# Aufruf im Quellbaum:  bash /pfad/zu/xt890-lineage17/patches-anwenden.sh
set -e
P="$(cd "$(dirname "$0")/patches" && pwd)"
for x in art bionic build/soong external/skia frameworks/base hardware/intel/common/libwsbm \
         hardware/interfaces hardware/ti/wpan system/core system/hardware/interfaces system/netd; do
  f="$P/$(echo "$x" | tr / _).patch"
  if git -C "$x" apply --reverse --check "$f" 2>/dev/null; then echo "schon drin: $x"; continue; fi
  git -C "$x" apply "$f" && echo "angewendet: $x"
done
if git -C device/motorola/smi log -1 --format=%s | grep -q "XT890: LineageOS 17.1 boot fixes"; then echo "schon drin: device/motorola/smi"
else git -C device/motorola/smi -c user.name=builder -c user.email=builder@localhost am "$P/device_motorola_smi.patch" && echo "angewendet: device/motorola/smi"; fi
if [ -f device/motorola/smi-patches/vendorsetup.sh ]; then
  mv device/motorola/smi-patches/vendorsetup.sh device/motorola/smi-patches/vendorsetup.sh.los16-disabled
  echo "LOS16-vendorsetup.sh deaktiviert"
fi
echo "Fertig."
