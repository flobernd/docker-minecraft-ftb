#!/bin/bash

# Catches a server that dies without a save when somebody asks Java for a thread dump, because the signal also ends the
# shell of the start script.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"
docker kill --signal QUIT "${container}" > /dev/null
docker stop --time 5 "${container}" > /dev/null
wait_for_log "server: saved the world"
