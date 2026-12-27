#!/bin/bash

# Catches a start that runs an error answer of the API as if it were the installer (#8).

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

echo '{"status": "error", "message": "No such version"}' > "${stub}/installer-error.json"

start_container
wait_for_exit 1
wait_for_log "No such version"
