#!/bin/bash

# Catches a start of an installed server that depends on an answer of the FTB API, with and without automatic updates.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

touch "${stub}/offline"

start_container
wait_for_log "server: Done"

start_container --env "AUTO_UPDATE=1"
wait_for_log "server: Done"
