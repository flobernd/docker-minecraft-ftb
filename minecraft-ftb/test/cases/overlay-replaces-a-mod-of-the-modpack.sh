#!/bin/bash

# Catches a mod of the modpack that stays next to the version of the user. The modpack brings the mod under a new file
# name with each version, and the names have brackets, a space and a Windows line end in the list.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

cat >> "${stub}/loader" <<'LOADER'
echo "pack" > "mods/[1.7] my mod-${version_id}.jar"
LOADER

mkdir -p "${stub}/overlay/mods"
echo "mine" > "${stub}/overlay/mods/[1.7] my mod-9.jar"
printf '# My version\r\nmods/[1.7] my mod-*.jar\r\n' > "${stub}/overlay/remove.txt"

start_container --env "FTB_MODPACK_VERSION_ID=100" --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"
start_container --env "FTB_MODPACK_VERSION_ID=110" --volume "${stub}/overlay:/overlay:ro"
wait_for_log "server: Done"

files=$(in_volume "ls mods; cat mods/*my*; ls remove.txt 2> /dev/null || true")
[ "${files}" = $'[1.7] my mod-9.jar\npack.jar\nmine' ] || fail "Unexpected files: ${files}"
