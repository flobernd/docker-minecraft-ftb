#!/bin/bash

# Runs each test case against an image, all at the same time.
#
# $1 = image

set -o nounset
# Ctrl-C then ends this script alone, and each case removes its container. A `docker run` that Ctrl-C interrupts leaves
# the container behind.
set -o monitor

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)
export IMAGE="$1"

logs=$(mktemp -d)
trap 'rm -rf "${logs}"' EXIT

names=()
pids=()
for file in "${SCRIPT_DIR}"/cases/*.sh
do
    name=$(basename "${file}" .sh)
    timeout --foreground 120 "${file}" > "${logs}/${name}" 2>&1 &
    names+=("${name}")
    pids+=("$!")
done

failed=0
for index in "${!names[@]}"
do
    name="${names[${index}]}"
    if wait "${pids[${index}]}"; then
        echo "ok      ${name}"
    else
        echo "FAILED  ${name}"
        sed 's/^/        /' "${logs}/${name}"
        failed=1
    fi
done

exit "${failed}"
