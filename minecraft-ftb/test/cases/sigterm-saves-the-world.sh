#!/bin/bash

# Catches a container that ends on SIGTERM while the server still saves, because the shell of the start script does not
# wait for it.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

# Java saves on both signals, and a real save takes a moment.
# shellcheck disable=SC2016
sed -i 's/^\$SIG{INT} = sub {$/$SIG{INT} = $SIG{TERM} = sub {\n    sleep 1;/' "${stub}/server"

start_container
wait_for_log "server: Done"
docker kill --signal TERM "${container}" > /dev/null
wait_for_log "server: saved the world"
