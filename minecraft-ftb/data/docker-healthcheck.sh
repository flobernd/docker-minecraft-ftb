#!/bin/bash

# $1 = key
property() {
    grep -soP "^$1=\K\S+" /var/lib/minecraft/server.properties
}

port=$(property server-port)
# With `server-ip`, the server listens on this address alone.
address=$(property server-ip)

# Check if server is listening
echo > "/dev/tcp/${address:-localhost}/${port:-25565}"
