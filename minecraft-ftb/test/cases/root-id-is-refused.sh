#!/bin/bash

# Catches a server that runs as root or in the group of root, because the id of the internal user or group is 0.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "UID=0"
wait_for_exit 1

start_container --env "GID=0"
wait_for_exit 1
