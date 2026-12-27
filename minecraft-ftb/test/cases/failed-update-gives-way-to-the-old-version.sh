#!/bin/bash

# Catches a return to the installed version after a failed update that starts the server on the files of both versions, or
# that forgets the installed version when the return fails as well.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

set_mods 100 foo-1.0.jar=1
set_mods 110 foo-1.1.jar=1 late.jar=1

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"

echo "late.jar" > "${stub}/installer-fails"
start_container --env "AUTO_UPDATE=1"
wait_for_exit 1

echo "foo-1.0.jar" > "${stub}/installer-fails"
start_container
wait_for_exit 1

rm "${stub}/installer-fails"
start_container
wait_for_log "server: Done"
mods=$(in_volume "ls mods; jq .versionId .manifest.json")
[ "${mods}" = $'foo-1.0.jar\n100' ] || fail "Unexpected mods: ${mods}"
