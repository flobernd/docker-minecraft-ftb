#!/bin/bash

# Catches a server that runs without USER_JVM_ARGS, or with a value that lost its quotes or backslashes on the way. The
# `start.sh` of Fabric and of Forge before Minecraft 1.17 does not read `user_jvm_args.txt`.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

cat > "${stub}/loader" <<'LOADER'
printf '#!/usr/bin/env sh\n"jre/21/bin/java" -Xmx6144M -jar fabric-server-launch.jar nogui' > start.sh
chmod 0744 start.sh
LOADER

cat > "${stub}/server" <<'SERVER'
#!/bin/bash
echo "java: ${_JAVA_OPTIONS:-}"
SERVER

start_container --env 'USER_JVM_ARGS=-Xmx4G -Dname="My Server" -Dpattern=a\.b'
wait_for_log 'java: -Xmx4G -Dname="My Server" -Dpattern=a\.b'
