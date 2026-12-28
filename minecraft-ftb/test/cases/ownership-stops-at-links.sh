#!/bin/bash

# Catches a change of the owner that follows a link in the volume to a file outside of it.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

in_volume "ln -s /etc/issue link"
owners=$(docker run --rm --name "${container}" --network none --volume "${container}:/var/lib/minecraft" "${IMAGE}" \
    stat --format %u link /etc/issue)
[ "${owners}" = $'99\n0' ] || fail "The link and its target belong to these users instead of 99 and 0: ${owners}"
