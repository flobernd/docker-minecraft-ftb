#!/bin/bash

# Catches an update that takes the latest release as its target when FTB withdrew the installed one. The start then ends
# with a refused downgrade.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_log "server: Done"

cat > "${stub}/pack.json" <<'EOF'
{
  "name": "Pack",
  "status": "success",
  "versions": [
    {"id": 100, "name": "100.0", "type": "release", "private": false, "updated": 1000},
    {"id": 110, "name": "110.0", "type": "archived", "private": false, "updated": 1100}
  ]
}
EOF

start_container --env "AUTO_UPDATE=1"
wait_for_log "server: Done"
