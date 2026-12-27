#!/bin/bash

# Catches a removal that takes a file of the modpack along, because the overlay once held a file at the same path. A
# reinstallation can have restored the original since then.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/config"
echo "mine" > "${stub}/overlay/config/mine.toml"
echo "mine" > "${stub}/overlay/config/pack.toml"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

rm "${stub}/overlay/config/pack.toml"

start_container --env "FORCE_REINSTALL=1" --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

content=$(in_volume "cat config/mine.toml config/pack.toml")
[ "${content}" = $'mine\nversion=110' ] || fail "Unexpected content: ${content}"
