#!/bin/bash

# Catches a new volume that other users of the host can read, and a start that resets the mode that the user chose.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mode_after_start() {
    docker run --rm --name "${container}" --network none --volume "${container}:/var/lib/minecraft" "${IMAGE}" \
        stat --format %a /var/lib/minecraft
}

mode=$(mode_after_start)
[ "${mode}" = "700" ] || fail "A new volume has the mode ${mode} instead of 700."

# Docker resets the owner and the mode of an empty volume to those in the image, so the volume needs a file.
in_volume "touch file && chown 99:99 /var/lib/minecraft && chmod 0750 /var/lib/minecraft"
mode=$(mode_after_start)
[ "${mode}" = "750" ] || fail "The start changed the mode of the volume from 750 to ${mode}."
