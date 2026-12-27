#!/bin/bash

# Catches links that are copied as links, and a second copy of each file from the hidden folders of a Kubernetes mount.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mkdir -p "${stub}/overlay/..2026_01_01/config"
echo "mine" > "${stub}/overlay/..2026_01_01/config/mine.toml"
ln -s ..2026_01_01 "${stub}/overlay/..data"
ln -s ..data/config "${stub}/overlay/config"

start_container --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

files=$(in_volume "find . -name mine.toml -type f")
[ "${files}" = "./config/mine.toml" ] || fail "Unexpected files: ${files}"
