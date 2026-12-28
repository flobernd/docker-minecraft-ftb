#!/bin/bash

# Catches a start that takes the installer of an earlier failed update for an unfinished one, although an update after it
# has succeeded. Releases up to 1.4.2 left such files behind.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

in_volume "touch --date '1 hour ago' /var/lib/minecraft/serverinstall_1_100"
start_container
wait_for_log "server: Done"
