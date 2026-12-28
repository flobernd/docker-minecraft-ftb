#!/bin/bash

# Catches a start that opens the RCON port without `ENABLE_RCON=1`.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"

start_container
wait_for_log "server: Done"
code=0
docker exec "${container}" rcon list || code=$?
[ "${code}" = 1 ] || fail "rcon stopped with exit code ${code} instead of 1."
