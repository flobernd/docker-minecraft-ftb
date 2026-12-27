#!/bin/bash

# Catches a failed download of the installer that counts as an unfinished update, although no file of the server changed.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"

echo '{"status": "error", "message": "Not available"}' > "${stub}/installer-error.json"
start_container --env "AUTO_UPDATE=1"
wait_for_exit 1

start_container
wait_for_log "server: Done"
