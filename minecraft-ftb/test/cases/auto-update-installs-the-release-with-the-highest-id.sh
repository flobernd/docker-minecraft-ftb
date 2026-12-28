#!/bin/bash

# Catches an update that misses a new release, or that takes a beta. The older release has the later `updated` time, as in
# the FTB pack 94.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

cat > "${stub}/pack.json" <<'EOF'
{
  "name": "Pack",
  "status": "success",
  "versions": [
    {"id": 100, "name": "100.0", "type": "release", "private": false, "updated": 1300},
    {"id": 110, "name": "110.0", "type": "release", "private": false, "updated": 1100},
    {"id": 120, "name": "120.0", "type": "beta", "private": false, "updated": 1200}
  ]
}
EOF

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"

start_container --env "AUTO_UPDATE=1"
wait_for_log "installer: installing version 110"
wait_for_log "server: Done"
