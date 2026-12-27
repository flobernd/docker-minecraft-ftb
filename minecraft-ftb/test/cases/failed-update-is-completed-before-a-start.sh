#!/bin/bash

# Catches a start during an outage of the FTB API after an update that failed halfway. A part of the mods can be missing
# then, and a server without them can damage the world.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"

touch "${stub}/installer-fails"
start_container --env "AUTO_UPDATE=1"
wait_for_exit 1

touch "${stub}/offline"
start_container --env "AUTO_UPDATE=1"
wait_for_exit 1
