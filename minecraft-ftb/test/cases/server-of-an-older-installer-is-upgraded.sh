#!/bin/bash

# Catches an upgrade that keeps the old mods of a server from an image before v1.3.4. The installer of these images wrote
# its list of files to `version.json`, which the FTB installer does not read.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

set_mods 100 foo-1.0.jar=1
set_mods 110 foo-1.1.jar=1

start_container --env "FTB_MODPACK_VERSION_ID=100"
wait_for_log "server: Done"
in_volume "
    jq '{parent: .id, id: .versionId, files: [.files[] | {name, path, sha1: .hash}]}' .manifest.json > version.json
    rm .manifest.json
"

start_container --env "FTB_MODPACK_VERSION_ID=110"
wait_for_log "server: Done"
mods=$(in_volume "ls mods")
[ "${mods}" = "foo-1.1.jar" ] || fail "Unexpected mods: ${mods}"
