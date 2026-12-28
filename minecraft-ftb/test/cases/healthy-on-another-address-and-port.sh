#!/bin/bash

# Catches a health check that probes the default address or port although 'server.properties' sets another one.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

printf '%s\n' "server-ip=127.0.0.2" "server-port=25570" > "${stub}/server.properties"
echo "cp /stub/server.properties ." >> "${stub}/loader"
sed -i 's/LocalPort => 25565/LocalAddr => "127.0.0.2", LocalPort => 25570/' "${stub}/server"

start_container
wait_for_healthy
