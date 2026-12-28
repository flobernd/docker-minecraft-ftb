#!/bin/bash

# Catches a start with USER_JVM_ARGS that removes the arguments of the installer from `user_jvm_args.txt`, which include
# its flags against CVE-2026-114938.

# shellcheck source-path=SCRIPTDIR source=../lib.sh
source "$(dirname "$0")/../lib.sh"

start_container --env "USER_JVM_ARGS=-Xmx4G"
wait_for_log "server: Done"
start_container --env "USER_JVM_ARGS=-Xmx4G"
wait_for_log "server: Done"

arguments=$(in_volume "cat /var/lib/minecraft/user_jvm_args.txt")
[ "${arguments}" = "-Xmx6144M
-XX:+UnlockDiagnosticVMOptions
-XX:-UseBASE64Intrinsics" ] || fail "user_jvm_args.txt holds: ${arguments}"
