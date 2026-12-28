#!/bin/bash

# Catches RCON that stays off for a server that ran without it, because Minecraft has written an empty password, or for
# a `server.properties` in the overlay, because its copy replaces the settings. Also catches a file with the password
# that other users of the host can read.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"
mkdir "${stub}/overlay"
printf '%s\n' 'enable-rcon=false' 'rcon.password=' > "${stub}/overlay/server.properties"

start_container --env "ENABLE_RCON=1" --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"
answer=$(docker exec "${container}" rcon list 2>&1) || fail "The command failed: ${answer}"
[ "${answer}" = "ran <list>" ] || fail "The server got another command: ${answer}"
mode=$(in_volume "stat --format %a server.properties")
[[ "${mode}" == *0 ]] || fail "The file with the password has the mode ${mode}."
