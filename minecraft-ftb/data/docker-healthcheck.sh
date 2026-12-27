#!/bin/bash

port=$(grep -soP '^server-port=\K\d+' /var/lib/minecraft/server.properties)

# Check if server is listening
echo > /dev/tcp/localhost/"${port:-25565}"
