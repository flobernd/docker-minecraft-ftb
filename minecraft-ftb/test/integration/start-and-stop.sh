#!/bin/bash

# Installs the latest version of a modpack, waits for its server and stops it.
#
# $1 = image
# $2 = modpack id

# shellcheck source-path=SCRIPTDIR source=lib.sh
source "$(dirname "$0")/lib.sh"

start_container
wait_until server_is_ready

# 7 GB in bytes. Java prints the limit that it applies, and the start script of an old modpack sets one of its own.
log_shows "-XX:MaxHeapSize=7516192768" || fail "USER_JVM_ARGS did not set the heap limit."

stop_server
