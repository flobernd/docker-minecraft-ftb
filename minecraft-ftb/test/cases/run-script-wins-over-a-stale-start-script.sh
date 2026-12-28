#!/bin/bash

# Catches a start that launches the mod loader from before an upgrade, through the `start.sh` that an image before
# v1.3.4 installed.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

cat >> "${stub}/loader" <<'LOADER'
printf '#!/bin/bash\n"jre/21/bin/java" @user_jvm_args.txt @libraries/old/unix_args.txt nogui' > start.sh
chmod 0755 start.sh
LOADER

start_container
wait_for_log "@libraries/unix_args.txt"
