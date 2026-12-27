#!/bin/bash

# Catches an overlay with nothing but `remove.txt` that counts as empty, a pattern that also matches a folder, and a list
# that the user of the server cannot read, without which the mods of the modpack would stay unnoticed.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

echo 'mkdir -p mods/1.7' >> "${stub}/loader"

mkdir -p "${stub}/overlay"
echo "mods/*" > "${stub}/overlay/remove.txt"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

mods=$(in_volume "ls mods")
[ "${mods}" = "1.7" ] || fail "Unexpected mods: ${mods}"

chmod 0600 "${stub}/overlay/remove.txt"
start_container --env "UID=12345" --volume "${stub}/overlay:/overlay:ro"
wait_for_exit 2
