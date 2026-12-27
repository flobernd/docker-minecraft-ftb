#!/bin/bash

# Catches an installer that runs as root in a volume that the server can change.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "installer: installing version 110 as uid 99"
