#!/bin/bash

# Catches a copy that keeps the mode of a read-only file, which the next start then cannot replace.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir "${stub}/overlay"

start_container
wait_for_log "server: Done"

# The mode of a file does not stop root, so both starts with the overlay run as the user of the server.
for content in first second
do
    rm -f "${stub}/overlay/mine.toml"
    echo "${content}" > "${stub}/overlay/mine.toml"
    chmod 0444 "${stub}/overlay/mine.toml"
    start_container --user 99:99 --volume "${stub}/overlay:/overlay:ro"
    wait_for_log "server: Done"
done

content=$(in_volume "cat mine.toml")
[ "${content}" = "second" ] || fail "Unexpected content: ${content}"
