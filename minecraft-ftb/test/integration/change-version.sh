#!/bin/bash

# Takes one server through each change of its modpack version.
#
# $1 = image
# $2 = modpack id
# $3 = version id
# $4 = higher version id, but not the latest one

# shellcheck source-path=SCRIPTDIR source=lib.sh
source "$(dirname "$0")/lib.sh"

old_version="$3"
new_version="$4"

installed_version() {
    jq '.versionId' "${data}/.manifest.json"
}

# $1 = version id
expect_version() {
    [ "$(installed_version)" = "$1" ] || fail "Version $(installed_version) is installed instead of $1."
}

echo "--- Install version ${old_version}"
start_container --env "FTB_MODPACK_VERSION_ID=${old_version}"
wait_until server_is_ready
expect_version "${old_version}"
stop_server

echo "--- Upgrade to version ${new_version}"
start_container --env "FTB_MODPACK_VERSION_ID=${new_version}"
wait_until log_shows "Starting modpack"
expect_version "${new_version}"

echo "--- Refuse the downgrade to version ${old_version}"
start_container --env "FTB_MODPACK_VERSION_ID=${old_version}"
wait_until log_shows "Detected downgrade"
[ "$(docker wait "${container}")" = "1" ] || fail "The container did not stop with exit code 1."
expect_version "${new_version}"

echo "--- Force the downgrade to version ${old_version}"
start_container --env "FTB_MODPACK_VERSION_ID=${old_version}" --env "FORCE_REINSTALL=1"
wait_until log_shows "Starting modpack"
expect_version "${old_version}"

echo "--- Reinstall version ${old_version}"
docker rm --force "${container}" > /dev/null
rm -r "${data}/mods"
start_container --env "FTB_MODPACK_VERSION_ID=${old_version}" --env "FORCE_REINSTALL=1"
wait_until log_shows "Starting modpack"
compgen -G "${data}/mods/*.jar" > /dev/null || fail "The reinstall did not bring the mods back."

echo "--- Update to the latest version"
start_container --env "AUTO_UPDATE=1"
wait_until server_is_ready
[ "$(installed_version)" -gt "${new_version}" ] || fail "Version $(installed_version) is still installed."
