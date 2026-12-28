#!/bin/bash

# Catches a client that ends after the first line, one that takes the rest of an answer for the next answer, and one that
# sends the line end of a Windows script to the server.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"

start_container --env "ENABLE_RCON=1"
wait_for_log "server: Done"
answers=$(printf 'list\r\nsay hello\r\n' | docker exec --interactive "${container}" rcon 2>&1) || fail "rcon failed: ${answers}"
[ "${answers}" = $'ran <list>\nran <say hello>' ] || fail "The answers do not match the commands: ${answers}"
