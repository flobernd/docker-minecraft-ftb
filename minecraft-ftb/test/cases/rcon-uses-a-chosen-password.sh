#!/bin/bash

# Catches a start that replaces a password from the user, and a client that ignores the port or the address, or sends the
# password with the backslashes that Java writes. Also catches a chosen password that other users of the host can read.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

mv "${stub}/rcon-server" "${stub}/server"
printf '%s' 'a:b=c#d!e\f' > "${stub}/rcon-password"
printf '%s\n' 'enable-rcon=false' 'rcon.password=a\:b\=c\#d\!e\\f' 'rcon.port=25580' 'server-ip=127.0.0.2' > "${stub}/server.properties"
echo "cp /stub/server.properties ." >> "${stub}/loader"

start_container --env "ENABLE_RCON=1"
wait_for_log "server: Done"
answer=$(docker exec "${container}" rcon say hello world 2>&1) || fail "The command failed: ${answer}"
[ "${answer}" = "ran <say hello world>" ] || fail "The server got another command: ${answer}"
mode=$(in_volume "stat --format %a server.properties")
[[ "${mode}" == *0 ]] || fail "The file with the password has the mode ${mode}."
