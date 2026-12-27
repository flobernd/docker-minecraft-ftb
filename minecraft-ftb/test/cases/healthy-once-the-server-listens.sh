#!/bin/bash

# Catches a health check that cannot run, and one that succeeds during the installation. Docker ends the start period at
# the first success, so the container would then turn unhealthy while the server boots.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

echo 'until [ -f /stub/finish-installation ]; do sleep 0.1; done' >> "${stub}/loader"

start_container
wait_for_log "installer: installing version"

deadline=$((SECONDS + 30))
until [ "$(docker inspect --format '{{len .State.Health.Log}}' "${container}")" != "0" ]; do
    [ "${SECONDS}" -lt "${deadline}" ] || fail "The health check did not run during the installation."
    sleep 0.2
done
status=$(docker inspect --format '{{.State.Health.Status}}' "${container}")
[ "${status}" = "starting" ] || fail "The container was ${status} during the installation."

touch "${stub}/finish-installation"
wait_for_healthy
