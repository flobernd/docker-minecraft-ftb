#!/bin/bash

# Catches a start that takes the leftovers of a failed first install for the files of the user, or a `version.json` that
# the modpack ships for a broken manifest.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

touch "${stub}/installer-fails"
start_container
wait_for_exit 1
in_volume "echo '{\"packID\": \"FTBLite3\"}' > /var/lib/minecraft/version.json"

rm "${stub}/installer-fails"
start_container
wait_for_log "server: Done"
