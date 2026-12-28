#!/bin/bash

# Shared by the tests with real modpacks. The data of the server is in a temporary directory below 'TMPDIR'.
#
# $1 = image
# $2 = modpack id

set -o errexit
set -o nounset
set -o pipefail

image="$1"
pack="$2"
container="ftb-integration-$$"
data=$(mktemp -d)

cleanup() {
    docker rm --force "${container}" > /dev/null 2>&1 || true
    rm -rf "${data}"
}
trap cleanup EXIT

fail() {
    echo "FAILED: $*"
    echo "--- container log"
    docker logs "${container}" 2>&1 | tail -n 300 || true
    exit 1
}

# $@ = further options of 'docker run'
# shellcheck disable=SC2120
start_container() {
    docker rm --force "${container}" > /dev/null 2>&1 || true
    # With the UID of the caller, the test can read the data and delete it.
    docker run --detach --interactive --tty \
        --name "${container}" \
        --volume "${data}:/var/lib/minecraft" \
        --env "UID=$(id -u)" \
        --env "FTB_MODPACK_ID=${pack}" \
        --env "ACCEPT_MOJANG_EULA=1" \
        --env "USER_JVM_ARGS=-Xms1G -Xmx7G -XX:+PrintCommandLineFlags" \
        "$@" \
        "${image}" > /dev/null
}

# $@ = command that succeeds as soon as the state is reached
wait_until() {
    local start="${SECONDS}"
    until "$@"; do
        if [ "$(docker inspect --format '{{.State.Running}}' "${container}")" != "true" ]; then
            # The last lines of the log can arrive after the check above.
            "$@" && break
            fail "The container stopped before: $*"
        fi
        [ "$((SECONDS - start))" -lt 1800 ] || fail "Timeout before: $*"
        sleep 2
    done
    echo "$* ($((SECONDS - start)) s)"
}

# $1 = text
log_shows() {
    # A pipe to 'grep --quiet' would fail on a long log, because 'docker logs' cannot write the rest of it.
    [[ "$(docker logs "${container}" 2>&1)" == *"$1"* ]]
}

server_is_ready() {
    # The server opens its port before it loads the world, so the state 'healthy' alone comes too early for a stop.
    [ "$(docker inspect --format '{{.State.Health.Status}}' "${container}")" = "healthy" ] && log_shows 'For help, type "help"'
}

# Stops the server within the time that the README recommends and checks that it saved the world.
stop_server() {
    local code

    # A server on Minecraft 1.7 can skip the save in its first seconds, while its mods still finish their start.
    sleep 30

    touch "${data}/before-stop"
    docker stop --time 60 "${container}" > /dev/null

    code=$(docker inspect --format '{{.State.ExitCode}}' "${container}")
    [ "${code}" != "137" ] || fail "The server did not stop within 60 seconds."
    [ "${data}/world/level.dat" -nt "${data}/before-stop" ] || fail "The server did not save the world."
}
