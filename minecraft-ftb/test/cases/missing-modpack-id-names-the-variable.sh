#!/bin/bash

# Catches a default in the image that hides a missing modpack id, so that the start fails without a word about it.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

docker run --detach --tty --name "${container}" --network none "${IMAGE}" > /dev/null
wait_for_exit 1
wait_for_log "FTB_MODPACK_ID"
