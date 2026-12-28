#!/bin/bash

# Catches a first install that overwrites the files of the user.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

in_volume "touch /var/lib/minecraft/server.properties"

start_container
wait_for_exit 1
wait_for_log "The destination directory is not empty"
