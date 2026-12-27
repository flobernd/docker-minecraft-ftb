#!/bin/bash

# Catches an overlay that is copied before the upgrade, which then replaces the file of the user.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/config"
echo "mine" > "${stub}/overlay/config/pack.toml"

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"

start_container --env "FTB_MODPACK_VERSION_ID=110" --volume "${stub}/overlay:/overlay:ro"
wait_for_log "installer: installing version 110"
wait_for_log "server: Done"

content=$(in_volume "cat config/pack.toml")
[ "${content}" = "mine" ] || fail "The file of the user is gone: ${content}"
