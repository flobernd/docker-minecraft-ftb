#!/bin/bash

# Catches an update after a failed one that keeps mods of the failed version, or misses mods that it has deleted. The
# installer only compares the versions, so it takes a mod that both of them hold for present.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

set_mods 100 core.jar=1 foo-1.0.jar=1
set_mods 110 core.jar=1 foo-1.1.jar=1 new.jar=1 late.jar=1
set_mods 120 bar.jar=1 core.jar=1 foo-1.0.jar=1

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"
in_volume "echo mine > /var/lib/minecraft/mods/core.jar"

echo "late.jar" > "${stub}/installer-fails"
start_container --env "AUTO_UPDATE=1"
wait_for_exit 1
mods=$(in_volume "ls mods")
[ "${mods}" = $'core.jar\nfoo-1.1.jar\nnew.jar' ] || fail "The failed update left other mods than expected: ${mods}"

sed --in-place 's/^    {"id": 110, .*/&,\n    {"id": 120, "name": "120.0", "type": "release", "private": false, "updated": 1200}/' "${stub}/pack.json"
start_container --env "AUTO_UPDATE=1"
wait_for_log "server: Done"

mods=$(in_volume "ls mods; cat mods/core.jar")
[ "${mods}" = $'bar.jar\ncore.jar\nfoo-1.0.jar\nmine' ] || fail "Unexpected mods: ${mods}"
