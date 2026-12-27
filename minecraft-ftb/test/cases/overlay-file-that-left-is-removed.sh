#!/bin/bash

# Catches a mod that stays after the user replaced it. With two versions of a mod, the server stops or loads the newest.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/mods"
echo "1.0" > "${stub}/overlay/mods/my mod-1.0.jar"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

mv "${stub}/overlay/mods/my mod-1.0.jar" "${stub}/overlay/mods/my mod-1.1.jar"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

mods=$(in_volume "ls mods")
[ "${mods}" = $'my mod-1.1.jar\npack.jar' ] || fail "Unexpected mods: ${mods}"
