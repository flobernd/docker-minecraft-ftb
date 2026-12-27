#!/bin/bash

# Catches a start that puts the files of another modpack over an installed one and its world.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

start_container --env "FTB_MODPACK_ID=2"
wait_for_exit 1
