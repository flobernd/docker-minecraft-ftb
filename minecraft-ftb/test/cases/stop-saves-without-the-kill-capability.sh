#!/bin/bash

# Catches a stop signal that does not reach the server, because a process of `root` passes it on without the capability
# to signal another user. A hardened setup leaves only the capabilities that the image needs.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --cap-drop ALL \
    --cap-add CHOWN --cap-add DAC_OVERRIDE --cap-add FOWNER --cap-add SETGID --cap-add SETUID
wait_for_log "server: Done"
docker stop --time 5 "${container}" > /dev/null
wait_for_log "server: saved the world"
