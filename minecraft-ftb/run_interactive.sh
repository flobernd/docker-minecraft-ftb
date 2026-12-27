#!/bin/bash

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)

# Without a history file, because the first installation refuses a folder that is not empty.
docker run -it --rm --name minecraft-ftb \
    -e "HISTFILE=" \
    -v "$SCRIPT_DIR/volume:/var/lib/minecraft" \
    flobernd/minecraft-ftb \
    /bin/bash
