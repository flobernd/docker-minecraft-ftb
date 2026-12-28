#!/bin/bash

# Catches a start script that keeps the stop signal from the server, which then dies without a save.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"
docker stop --time 5 "${container}" > /dev/null
wait_for_log "server: saved the world"
