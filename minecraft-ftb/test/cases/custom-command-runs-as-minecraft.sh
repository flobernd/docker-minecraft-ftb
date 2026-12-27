#!/bin/bash

# Catches a command other than the start script that fails, because only the start of the server creates the user, or
# that runs as root.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

user=$(docker run --rm --name "${container}" --network none "${IMAGE}" id --user --name)
[ "${user}" = "minecraft" ] || fail "The command ran as '${user}' instead of 'minecraft'."
