#!/bin/bash

# Shared by the test cases. Each case gets a container, a volume and a copy of the stubs of its own, so that the cases
# can run side by side.

set -o errexit
set -o nounset
set -o pipefail

# The user of the server reads the files, whatever the umask of the caller is.
umask 022

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)
container="ftb-test-$(basename "$0" .sh)-$$"
stub=$(mktemp -d)

cp "${test_dir}"/stub/* "${stub}"
chmod -R a+rX "${stub}"

cleanup() {
    docker rm --force "${container}" > /dev/null 2>&1 || true
    docker volume rm --force "${container}" > /dev/null 2>&1 || true
    rm -rf "${stub}"
}
trap cleanup EXIT

fail() {
    echo "FAILED: $*"
    echo "--- container log"
    docker logs "${container}" 2>&1 | tail -n 30 || true
    exit 1
}

# $@ = further options of 'docker run', which win over the defaults
# shellcheck disable=SC2120
start_container() {
    docker rm --force "${container}" > /dev/null 2>&1 || true
    docker run --detach --interactive --tty \
        --name "${container}" \
        --network none \
        --health-interval 1s \
        --health-start-interval 1s \
        --volume "${container}:/var/lib/minecraft" \
        --volume "${stub}:/stub:ro" \
        --volume "${stub}/curl:/usr/local/bin/curl:ro" \
        --env "FTB_MODPACK_ID=1" \
        --env "ACCEPT_MOJANG_EULA=1" \
        "$@" \
        "${IMAGE}" > /dev/null
}

# $1 = text
log_shows() {
    # With a pipe to 'grep --quiet', 'docker logs' would fail when 'grep' ends before the whole log is written.
    [[ "$(docker logs "${container}" 2>&1)" == *"$1"* ]]
}

# $1 = text that the log has to show
wait_for_log() {
    local deadline=$((SECONDS + 30))
    until log_shows "$1"; do
        if [ "$(docker inspect --format '{{.State.Running}}' "${container}")" != "true" ]; then
            # The last lines can arrive after the check above.
            log_shows "$1" && return 0
            fail "The container stopped before it printed: $1"
        fi
        [ "${SECONDS}" -lt "${deadline}" ] || fail "The container did not print: $1"
        sleep 0.2
    done
}

wait_for_healthy() {
    local deadline=$((SECONDS + 30))
    until [ "$(docker inspect --format '{{.State.Health.Status}}' "${container}")" = "healthy" ]; do
        [ "${SECONDS}" -lt "${deadline}" ] || fail "The container did not become healthy."
        sleep 0.2
    done
}

# $1 = expected exit code
wait_for_exit() {
    local code
    code=$(timeout 30 docker wait "${container}") || fail "The container did not stop."
    [ "${code}" = "$1" ] || fail "The container stopped with exit code ${code} instead of $1."
}

# $1 = shell command that runs as root on the volume
in_volume() {
    docker run --rm --network none --entrypoint /bin/bash \
        --volume "${container}:/var/lib/minecraft" \
        "${IMAGE}" -c "$1"
}

# Sets the mods that a version of the modpack holds.
#
# $1 = version id
# $@ = mods as <file name>=<hash>
set_mods() {
    jq --null-input '
        {status: "success", files: [$ARGS.positional[] | split("=") | {path: "./mods", name: .[0], sha1: .[1]}]}
    ' --args "${@:2}" > "${stub}/files-$1.json"
}
