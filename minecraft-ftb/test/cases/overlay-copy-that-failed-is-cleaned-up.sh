#!/bin/bash

# Catches a start after a failed copy that keeps a mod which the user has replaced since then, or that fails again on the
# file which stopped the copy, because a folder of the server has the same name.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/mods"
echo "1.0" > "${stub}/overlay/mods/mymod-1.0.jar"
echo "wrong" > "${stub}/overlay/config"
start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_exit 1

rm "${stub}/overlay/config"
mv "${stub}/overlay/mods/mymod-1.0.jar" "${stub}/overlay/mods/mymod-1.1.jar"
start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"
mods=$(in_volume "ls mods")
[ "${mods}" = $'mymod-1.1.jar\npack.jar' ] || fail "Unexpected mods: ${mods}"
