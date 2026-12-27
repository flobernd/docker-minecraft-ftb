#!/bin/bash

# Catches a health check that probes the default port although 'server.properties' sets another one.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

echo 'echo "server-port=25570" > server.properties' >> "${stub}/loader"
sed -i 's/LocalPort => 25565/LocalPort => 25570/' "${stub}/server"

start_container
wait_for_healthy
