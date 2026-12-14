#!/bin/bash
# Applies all XT890 fixes to a freshly synced LineageOS 17.1 tree.
# Run from the top of the source tree:  bash /path/to/xt890-lineage17/apply-patches.sh
# Safe to run more than once.
set -e
P="$(cd "$(dirname "$0")/patches" && pwd)"
for x in art bionic build/soong external/skia frameworks/base hardware/intel/common/libwsbm \
         hardware/interfaces hardware/ti/wpan system/core system/hardware/interfaces system/netd; do
  f="$P/$(echo "$x" | tr / _).patch"
  if git -C "$x" apply --reverse --check "$f" 2>/dev/null; then echo "already applied: $x"; continue; fi
  git -C "$x" apply "$f" && echo "applied: $x"
done
if git -C device/motorola/smi log -1 --format=%s | grep -q "XT890: LineageOS 17.1 boot fixes"; then
  echo "already applied: device/motorola/smi"
else
  git -C device/motorola/smi -c user.name=builder -c user.email=builder@localhost am "$P/device_motorola_smi.patch"
  echo "applied: device/motorola/smi"
fi
if [ -f device/motorola/smi-patches/vendorsetup.sh ]; then
  mv device/motorola/smi-patches/vendorsetup.sh device/motorola/smi-patches/vendorsetup.sh.los16-disabled
  echo "disabled LineageOS 16 vendorsetup.sh"
fi
echo "Done."
