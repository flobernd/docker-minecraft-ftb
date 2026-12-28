#!/bin/bash

# Catches a start that fails on a file of another owner that is mounted read-only, for example `ops.json`.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

echo "[]" > "${stub}/ops.json"
start_container --volume "${stub}/ops.json:/var/lib/minecraft/ops.json:ro"
wait_for_log "server: Done"
