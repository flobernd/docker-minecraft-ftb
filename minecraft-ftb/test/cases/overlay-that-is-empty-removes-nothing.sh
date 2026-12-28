#!/bin/bash

# Catches a removal of all mods of the user after Docker created an empty folder for a missing mount source.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/mods" "${stub}/empty"
echo "1.0" > "${stub}/overlay/mods/mymod.jar"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

start_container --volume "${stub}/empty:/overlay:ro"
wait_for_log "server: Done"

mods=$(in_volume "ls mods")
[ "${mods}" = $'mymod.jar\npack.jar' ] || fail "Unexpected mods: ${mods}"
