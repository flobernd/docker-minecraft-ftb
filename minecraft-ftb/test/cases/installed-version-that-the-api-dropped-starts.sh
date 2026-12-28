#!/bin/bash

# Catches an installed server that does not start, because the FTB API no longer lists its version.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

sed --in-place '/"id": 110/d; s/"updated": 1000},/"updated": 1000}/' "${stub}/pack.json"
start_container
wait_for_log "server: Done"
