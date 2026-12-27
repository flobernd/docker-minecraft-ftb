#!/bin/bash

# Catches a server on Java 8 that runs without USER_JVM_ARGS and prints nothing about it, because the value is longer
# than the 1023 characters that Java 8 reads.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "USER_JVM_ARGS=-Dkey=$(printf '%02000d' 0)"
wait_for_log "server: Done"
in_volume "rm -r /var/lib/minecraft/* /var/lib/minecraft/.manifest.json"

cat > "${stub}/loader" <<'LOADER'
mkdir -p jre/8.0.312+7/bin
cp jre/21/bin/java jre/8.0.312+7/bin/java
printf '#!/usr/bin/env sh\n"jre/8.0.312+7/bin/java" -Xmx6144M -jar forge-1.16.5-36.2.39.jar nogui' > start.sh
chmod 0744 start.sh
LOADER

longest="-Dkey=$(printf '%01017d' 0)"

start_container --env "USER_JVM_ARGS=${longest}"
wait_for_log "server: Done"

start_container --env "USER_JVM_ARGS=${longest}0"
wait_for_exit 1
wait_for_log "USER_JVM_ARGS"
