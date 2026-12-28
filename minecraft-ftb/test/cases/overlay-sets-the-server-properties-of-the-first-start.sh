#!/bin/bash

# Catches a first start that ignores the `server.properties` of the user, because a mod of the modpack replaces the file
# with its `default-server.properties`. The world would then get the wrong seed.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

echo 'echo "level-seed=pack" > default-server.properties' >> "${stub}/loader"
cat > "${stub}/server" <<'SERVER'
#!/bin/bash
cp default-server.properties server.properties
echo "server: $(cat server.properties)"
SERVER

mkdir -p "${stub}/overlay"
echo "level-seed=mine" > "${stub}/overlay/server.properties"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: level-seed=mine"
