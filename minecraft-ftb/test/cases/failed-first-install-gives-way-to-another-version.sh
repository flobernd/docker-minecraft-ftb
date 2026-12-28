#!/bin/bash

# Catches an installation that keeps mods of another version, whose first installation has failed.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

set_mods 100 foo-1.0.jar=1
set_mods 110 foo-1.1.jar=1 late.jar=1

echo "late.jar" > "${stub}/installer-fails"
start_container
wait_for_exit 1

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"
mods=$(in_volume "ls mods")
[ "${mods}" = "foo-1.0.jar" ] || fail "Unexpected mods: ${mods}"
