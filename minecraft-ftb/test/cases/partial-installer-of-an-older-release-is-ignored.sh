#!/bin/bash

# Catches a healthy server that does not start during an outage of the FTB API, because release 1.4.2 was stopped while
# it downloaded an installer.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

in_volume "echo partial > serverinstall_1_100"
touch "${stub}/offline"
start_container
wait_for_log "server: Done"
