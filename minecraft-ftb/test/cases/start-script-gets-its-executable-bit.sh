#!/bin/bash

# Catches a start that fails because `start.sh` is not executable, on the first start and on an installed server. The
# FTB installer writes the file that way for Fabric and for Forge before Minecraft 1.17.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

cat > "${stub}/loader" <<'LOADER'
printf '#!/usr/bin/env sh\n"jre/21/bin/java" -Xmx6144M -jar fabric-server-launch.jar nogui' > start.sh
chmod 0644 start.sh
LOADER

start_container
wait_for_log "server: Done"

in_volume "chmod 0644 /var/lib/minecraft/start.sh"
start_container
wait_for_log "server: Done"
