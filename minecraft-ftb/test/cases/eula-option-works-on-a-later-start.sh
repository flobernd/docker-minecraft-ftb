#!/bin/bash

# Catches a start that accepts the EULA without the option, and one that ignores the option once the server has written
# an `eula.txt` with `eula=false`.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "ACCEPT_MOJANG_EULA=0"
wait_for_log "You need to agree to the EULA"
wait_for_exit 0

start_container
wait_for_log "server: Done"
