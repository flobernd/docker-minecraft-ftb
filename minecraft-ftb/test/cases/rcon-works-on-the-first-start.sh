#!/bin/bash

# Catches RCON that stays off on the first start, because a mod of the modpack replaces `server.properties` with its
# `default-server.properties`.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"
cat >> "${stub}/loader" <<'LOADER'
echo "motd=Pack" > default-server.properties
sed --in-place '2i cp default-server.properties server.properties' run.sh
LOADER

start_container --env "ENABLE_RCON=1"
wait_for_log "server: Done"
answer=$(docker exec "${container}" rcon list 2>&1) || fail "The command failed: ${answer}"
[ "${answer}" = "ran <list>" ] || fail "The server got another command: ${answer}"
