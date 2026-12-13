#!/bin/bash
# Startet einen Befehl in der LOS-17.1-Bauumgebung (Quellbaum unter /src)
exec podman run --rm -i --userns=keep-id -e USER=builder -e HOME=/tmp/home \
  -e CCACHE_DIR=/ccache -e USE_CCACHE=1 -e CCACHE_EXEC=/usr/bin/ccache \
  -v $HOME/android/los17:/src:Z -v $HOME/android/ccache:/ccache:Z \
  -w /src los17-build bash -c "mkdir -p /tmp/home; $*"
