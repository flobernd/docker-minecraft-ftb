#!/bin/bash

# Catches a start without a mod of the user, whose blocks the server then deletes from the world.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/mods"
ln -s /missing.jar "${stub}/overlay/mods/mymod.jar"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_exit 1
wait_for_log "'mods/mymod.jar'"
