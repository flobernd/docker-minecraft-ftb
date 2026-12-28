#!/bin/bash

set -e

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)

"$SCRIPT_DIR/build.sh"
docker compose --project-directory "$SCRIPT_DIR" up
docker compose --project-directory "$SCRIPT_DIR" down
