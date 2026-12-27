#!/bin/bash

# Catches a setup of the user that refuses an id of the base image. 99:100 is the usual pair on Unraid, and Debian uses
# the group 100.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "UID=65534" --env "GID=100"
wait_for_log "server: Done"
owner=$(in_volume "stat --format %u:%g mods/pack.jar")
[ "${owner}" = "65534:100" ] || fail "The files of the pack belong to ${owner} instead of 65534:100."
