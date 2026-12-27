#!/bin/bash

# Catches a client that reports success for a command that the server refused.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"
printf '%s' 'another password' > "${stub}/rcon-password"

start_container --env "ENABLE_RCON=1"
wait_for_log "server: Done"
code=0
docker exec "${container}" rcon list || code=$?
[ "${code}" = 1 ] || fail "rcon stopped with exit code ${code} instead of 1."
