#!/bin/bash

# Catches a client that stops at the first of several packets, and a start that leaves RCON off or without a password.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"

start_container --env "ENABLE_RCON=1"
wait_for_log "server: Done"
answer=$(docker exec "${container}" rcon help 2>&1) || fail "The command failed: ${answer}"
[[ "${answer}" == first*last && "${#answer}" = 9009 ]] || fail "The answer is not complete: ${answer}"
