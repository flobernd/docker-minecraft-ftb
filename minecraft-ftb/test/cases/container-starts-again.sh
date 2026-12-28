#!/bin/bash

# Catches a second start of the same container that fails, because the first one has already created the user.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container
wait_for_healthy
docker stop --time 5 "${container}" > /dev/null
docker start "${container}" > /dev/null
wait_for_healthy
