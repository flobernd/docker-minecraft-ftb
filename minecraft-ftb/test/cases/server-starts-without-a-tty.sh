#!/bin/bash

# Catches a start that needs a terminal. Services such as a container scheduler often provide none.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --interactive=false --tty=false
wait_for_log "server: Done"
