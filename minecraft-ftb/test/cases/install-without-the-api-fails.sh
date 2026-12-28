#!/bin/bash

# Catches a start that goes on without the FTB API although it has to install something: the first version, or a pinned
# version that differs from the installed one.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

touch "${stub}/offline"
start_container
wait_for_exit 1
wait_for_log "Please check the modpack id"

rm "${stub}/offline"
start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"

touch "${stub}/offline"
start_container --env "FTB_MODPACK_VERSION_ID=110"
wait_for_exit 1
