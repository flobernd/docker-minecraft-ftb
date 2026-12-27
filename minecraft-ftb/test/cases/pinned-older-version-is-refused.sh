#!/bin/bash

# Catches a downgrade without `FORCE_REINSTALL`, which can destroy a world that the newer version has changed.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_exit 1
wait_for_log "Detected downgrade"
