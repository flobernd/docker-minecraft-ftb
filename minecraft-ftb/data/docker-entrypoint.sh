#!/bin/bash

set -o pipefail
set -o nounset
set -e
# Bash clears `set -e` inside of `$(...)` otherwise.
shopt -s inherit_errexit

ansi_rst="\e[0m"
ansi_b="\e[94m"
ansi_g="\e[92m"
ansi_r="\e[31m"

echoerr() {
    echo -e "${ansi_r}ERROR:${ansi_rst} $*" 1>&2;
}

echoinfo() {
    echo -e "${ansi_b}INFO:${ansi_rst} $*"
}

check_environment() {
    local mandatory=(
        "FTB_MODPACK_ID"
    )

    local missing=false
    for value in "${mandatory[@]}"
    do
        if [ -z "${!value}" ]; then
            missing=true
            echoerr "Missing mandatory environment variable: '${ansi_b}${value}${ansi_rst}'"
        fi
    done

    if [ "${missing}" = true ]; then
        return 1
    fi
}

check_tty() {
    # For some reason, the server process does not shut down gracefully, if no TTY is present ...

    if [ ! -t 0 ] ; then
        echoerr "The server process requires a TTY. Please pass the '--tty' switch (Docker) or use 'tty: true' (Docker Compose)."
        return 1
    fi
}

setup_minecraft_user() {
    if [ "${UID}" -eq 0 ] || [ "${GID}" -eq 0 ]; then
        echoerr "The '${ansi_b}UID${ansi_rst}' and '${ansi_b}GID${ansi_rst}' variables cannot be '0', because the server must not run as 'root'."
        return 1
    fi

    # `--non-unique` allows ids that Debian uses itself, for example '100' of the group 'users'.

    if ! getent group minecraft > /dev/null; then
        groupadd \
            --gid "${GID}" \
            --non-unique \
            --system \
            minecraft
    fi

    if ! getent passwd minecraft > /dev/null; then
        useradd \
            --gid "${GID}" \
            --home-dir /var/lib/minecraft \
            --non-unique \
            --system \
            --uid "${UID}" \
            minecraft
    fi
}

setup_minecraft_directory() {
    # Docker creates a missing directory as 'root' and lets each user of the host read it. A directory with another
    # owner keeps its mode, because the user can have chosen it.
    if [ -O /var/lib/minecraft ]; then
        chmod 0700 /var/lib/minecraft
    fi

    # Backup tools read a file again when its change time is new, so files with the right owner stay untouched.
    # `-h` keeps the change inside the volume, because a link can point to a file outside of it.
    find /var/lib/minecraft \( ! -user minecraft -o ! -group minecraft \) -exec chown -h minecraft:minecraft {} + \
        || echoinfo "The owner of some files could not be changed, for example of a file that is mounted read-only."
}

# $1 = modpack id
# rt = modpack info JSON payload
fetch_modpack_info() {
    local response
    response=$(curl --fail --connect-timeout 30 --max-time 30 --retry 3 --retry-delay 5 --no-progress-meter "https://api.feed-the-beast.com/v1/modpacks/public/modpack/$1")

    if [ -z "${response}" ] || [ "$(echo "${response}" | jq -r '.status')" != "success" ]; then
        echoerr "Failed to fetch modpack info. Please check if the modpack id [${ansi_g}$1${ansi_rst}] is correct."
        echoerr "$(echo "${response}" | jq -r '.message')"
        return 1
    fi

    echo "${response}"
}

# $1 = modpack info JSON payload
# rt = latest modpack version id
query_latest_version_id() {
    # shellcheck disable=SC2155
    local result=$(echo "$1" | jq -r '[.versions | sort_by(.updated) | reverse | .[] | select((.type | ascii_downcase == "release") and .private == false) | .id][0]')

    if [ -z "${result}" ]; then
        echoerr "The selected modpack does not have a public release."
        return 1
    fi

    echo "${result}"
}

# $1 = modpack info JSON payload
# $2 = modpack version id
# rt = modpack version info JSON payload
query_version_info() {
    # shellcheck disable=SC2155
    local result=$(echo "$1" | jq -r ".versions[] | select(.id == $2)")

    if [ -z "${result}" ]; then
        echoerr "Failed to query version info. Please check if the modpack version id [${ansi_g}$2${ansi_rst}] is correct."
        return 1
    fi

    echo "${result}"
}

# $1 = modpack id
# $2 = modpack version id
get_and_run_installer() {
    # shellcheck disable=SC2155
    local architecture="$([ "$(uname -m)" == "x86_64" ] && echo "linux" || echo "arm/linux")"

    local pack_url="https://api.feed-the-beast.com/v1/modpacks/public/modpack/${1}/${2}/server/${architecture}"
    local pack_installer="/var/lib/minecraft/serverinstall_${1}_${2}"

    # Download the installer
    local content_type
    content_type=$(curl --fail --connect-timeout 30 --max-time 120 --retry 3 --retry-delay 5 --no-progress-meter -w '%{content_type}' -o "${pack_installer}" "${pack_url}")

    if [ "$content_type" != "application/octet-stream" ]; then
        echoerr "Failed to download the modpack installer. Unexpected response from server."

        if [ "$content_type" = "application/json" ]; then
            # shellcheck disable=SC2155
            echoerr "$(jq -r '.message' "${pack_installer}")"
        fi
        
        rm "${pack_installer}"
        return 1
    fi

    chmod +x "${pack_installer}"

    # Install- or update the modpack
    "${pack_installer}" --auto --force
    rm "${pack_installer}"
}

locate_start_script() {
    local path="/var/lib/minecraft"

    # With both files present, `start.sh` is a leftover of the installer that images before v1.3.4 used. It still
    # launches the mod loader from before the upgrade that wrote `run.sh`.
    if [ -f "${path}/run.sh" ]; then
        echo "${path}/run.sh"
        return 0
    fi

    if [ -f "${path}/start.sh" ]; then
        echo "${path}/start.sh"
        return 0
    fi

    echoerr "Failed to locate 'start.sh' or 'run.sh' script."
    echoerr "Please open an issue here: https://github.com/flobernd/docker-minecraft-ftb"
    return 1
}

# Releases up to 1.4.2 overwrote this file with `USER_JVM_ARGS`. That dropped the two flags which the FTB installer sets
# against CVE-2026-114938 for Java 17 and newer. Each modpack that reads the file runs on one of these versions. The last
# `-Xmx` stays, because the installer appends the one of the modpack only at an upgrade.
restore_user_jvm_args_file() {
    local file="/var/lib/minecraft/user_jvm_args.txt" max_heap

    if [ -f "${file}" ] && [[ "$(head -n 1 "${file}")" == '# Generated by "docker-minecraft-ftb"'* ]]; then
        max_heap=$(sed -n '/^-Xmx/p' "${file}" | tail -n 1)
        printf "%s\n" "-XX:+UnlockDiagnosticVMOptions" "-XX:-UseBASE64Intrinsics" "${max_heap}" > "${file}"
    fi
}

# $1 = start script
export_user_jvm_args() {
    if [ -z "${USER_JVM_ARGS}" ]; then
        return 0
    fi

    # Java 8 ignores a longer value and prints nothing about it. Images before v1.3.4 named its folder `jdk8u312-b07-jre`.
    if [ "${#USER_JVM_ARGS}" -gt 1023 ] && grep --quiet --extended-regexp '"jre/(jdk|1\.)?8[.u]' "$1"; then
        echoerr "The '${ansi_b}USER_JVM_ARGS${ansi_rst}' variable has ${#USER_JVM_ARGS} characters, but this modpack uses Java 8, which reads 1023 at most."
        return 1
    fi

    # Java applies this variable after its command line, so these arguments win over the ones in the start script and in
    # `user_jvm_args.txt`.
    export _JAVA_OPTIONS="${USER_JVM_ARGS}"
}

if [ "$(id -u)" = "0" ]; then
    # Bash gets a stop signal alone here, and would go on with the start when the current command ends.
    trap 'exit 130' INT TERM

    setup_minecraft_user
    setup_minecraft_directory

    # The server can change each file in the volume, so 'root' runs nothing from it and writes nothing to it. The
    # environment stays as it is, because the second run of this script reads its variables.
    export HOME=/var/lib/minecraft
    # With `--no-new-privs`, no program with a setuid bit, such as `su`, gives the server or a mod another user.
    exec setpriv --reuid=minecraft --regid=minecraft --init-groups --no-new-privs "$0" "$@"
fi

# A start script can run Java as the child of a shell, so the stop signal has to go to the whole process group. SIGTERM
# becomes SIGINT, because a shell waits for Java after SIGINT and ends at once on SIGTERM, before the server has saved.
# dumb-init starts after the change of the user, because `root` may lack the capability to signal another user.
if [ "$(cat "/proc/${PPID}/comm" 2> /dev/null)" != "dumb-init" ]; then
    exec dumb-init --rewrite 15:2 -- "$0" "$@"
fi

if [ "$1" = "/var/lib/minecraft/start.sh" ] || [ "$1" = "/var/lib/minecraft/run.sh" ]; then
    check_tty
    check_environment

    manifest_found=false
    local_pack_id=0
    local_version_id=0
    target_pack_id="${FTB_MODPACK_ID}"
    target_version_id="${FTB_MODPACK_VERSION_ID:=0}"

    # Parse local modpack info

    if [ -f /var/lib/minecraft/version.json ]; then
        local_pack_id=$(jq '.parent' /var/lib/minecraft/version.json)
        local_version_id=$(jq '.id' /var/lib/minecraft/version.json)
        manifest_found=true
    fi

    if [ -f /var/lib/minecraft/.manifest.json ]; then
        local_pack_id=$(jq '.id' /var/lib/minecraft/.manifest.json)
        local_version_id=$(jq '.versionId' /var/lib/minecraft/.manifest.json)
        manifest_found=true
    fi

    if [ $manifest_found = true ]; then
        if [ -z "${local_pack_id}" ] || [ -z "${local_version_id}" ]; then
            echoerr "A modpack is already installed, but the '.manifest.json' or 'version.json' could not be parsed."
            exit 1
        fi

        if [ "${local_pack_id}" -ne "${target_pack_id}" ]; then
            echoerr "A modpack is already installed, but the modpack id [${ansi_g}${local_pack_id}${ansi_rst}] does not " \
                    "match the configured modpack id [${ansi_g}${target_pack_id}${ansi_rst}]."
            exit 1
        fi
    fi

    # Fetch modpack info

    modpack_info=$(fetch_modpack_info "${target_pack_id}")
    modpack_name=$(echo "${modpack_info}" | jq -r '.name')

    echo -e "Selected modpack '${ansi_b}${modpack_name}${ansi_rst}' [${ansi_g}${target_pack_id}${ansi_rst}]"

    # Query latest version

    latest_version_id=$(query_latest_version_id "${modpack_info}")
    latest_version_info=$(query_version_info "${modpack_info}" "${latest_version_id}")
    latest_version_name=$(echo "${latest_version_info}" | jq -r '.name')

    # Determine target version

    if [ "${target_version_id}" == 0 ]; then
        if [ "${local_pack_id}" -eq 0 ] || [ "${AUTO_UPDATE}" == 1 ]; then
            target_version_id=${latest_version_id}
        else
            target_version_id=${local_version_id}
        fi
    fi

    target_version_info=$(query_version_info "${modpack_info}" "${target_version_id}")
    target_version_name=$(echo "${target_version_info}" | jq -r '.name')

    restore_user_jvm_args_file

    # Install modpack

    if [ "${local_pack_id}" -eq 0 ] || [ "${FORCE_REINSTALL}" == 1 ]; then
        echo -e "Installing modpack version '${ansi_b}${target_version_name}${ansi_rst}' [${ansi_g}${target_version_id}${ansi_rst}]"

        # shellcheck disable=SC2012
        if [ "${FORCE_REINSTALL}" != 1 ] && [ "$(ls -A . | wc -l)" -ne 0 ]; then
            echoerr "The destination directory is not empty. Installing the modpack could lead to data loss."
            echoerr "To continue, set the 'FORCE_REINSTALL' environment variable to '1' and retry."
            exit 1
        fi

        get_and_run_installer "${target_pack_id}" "${target_version_id}"
        local_pack_id="${target_pack_id}"
        local_version_id="${target_version_id}"
    fi

    # Query local version

    local_version_info=$(query_version_info "${modpack_info}" "${local_version_id}")
    local_version_name=$(echo "${local_version_info}" | jq -r '.name')

    # Prevent modpack downgrade

    if [ "${local_version_id}" -gt "${target_version_id}" ]; then
        echoerr "Detected downgrade from version " \
                "'${ansi_b}${local_version_name}${ansi_rst}' [${ansi_g}${local_version_id}${ansi_rst}] to" \
                "'${ansi_b}${target_version_name}${ansi_rst}' [${ansi_g}${target_version_id}${ansi_rst}]."
        echoerr "To continue, set the 'FORCE_REINSTALL' environment variable to '1' and retry."
        exit 1
    fi

    # Upgrade modpack

    if [ "${local_version_id}" -lt "${target_version_id}" ]; then
        echo -e "Upgrading modpack from version " \
                "'${ansi_b}${local_version_name}${ansi_rst}' [${ansi_g}${local_version_id}${ansi_rst}] to" \
                "'${ansi_b}${target_version_name}${ansi_rst}' [${ansi_g}${target_version_id}${ansi_rst}]."

        get_and_run_installer "${target_pack_id}" "${target_version_id}"
        local_version_id="${target_version_id}"
        local_version_name="${target_version_name}"
    fi

    # Show info, if a newer version is available

    if [ "${local_version_id}" -lt "${latest_version_id}" ]; then
        echoinfo "A newer version '${ansi_b}${latest_version_name}${ansi_rst}' [${ansi_g}${latest_version_id}${ansi_rst}] is available."
    fi

    # Accept Mojang EULA

    if [ ! -f eula.txt ] && [ "${ACCEPT_MOJANG_EULA:=0}" == 1 ]; then
        printf "eula=true\n" > eula.txt
    fi

    # Start modpack

    start_script=$(locate_start_script) || exit $?

    # The FTB installer writes `start.sh` without the executable bit. With `--user`, an executable script can belong to
    # another user, and chmod would fail on it.
    if [ ! -x "${start_script}" ]; then
        chmod +x "${start_script}"
    fi

    # These signals would end the shell of a start script while the server runs on. SIGQUIT asks Java for a thread dump,
    # which it also prints when it starts with the signal ignored.
    trap '' HUP QUIT

    # Make sure to use the correct start script for the installed modpack and version
    set -- "${start_script}" "${@:2}"

    # The installer starts Java as well, for the mod loader, and must not get the arguments of the server.
    export_user_jvm_args "${start_script}"

    echo -e "Starting modpack '${ansi_b}${modpack_name}${ansi_rst}' [${ansi_g}${target_pack_id}${ansi_rst}]" \
            "version '${ansi_b}${local_version_name}${ansi_rst}' [${ansi_g}${local_version_id}${ansi_rst}]"
fi

exec "$@"
