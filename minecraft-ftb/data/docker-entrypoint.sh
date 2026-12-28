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

overlay_list="/var/lib/minecraft/.overlay-files"
removal_list="/overlay/remove.txt"

echoerr() {
    echo -e "${ansi_r}ERROR:${ansi_rst} $*" 1>&2
}

echoinfo() {
    echo -e "${ansi_b}INFO:${ansi_rst} $*"
}

# $1 = name
# $2 = id
# rt = label for the log
format_label() {
    echo "'${ansi_b}$1${ansi_rst}' [${ansi_g}$2${ansi_rst}]"
}

check_environment() {
    if [ -z "${FTB_MODPACK_ID}" ]; then
        echoerr "Missing mandatory environment variable: '${ansi_b}FTB_MODPACK_ID${ansi_rst}'"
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
# $2 = number of retries
# rt = modpack info JSON payload
fetch_modpack_info() {
    curl --fail --max-time 30 --retry "$2" --retry-delay 5 --no-progress-meter "https://api.feed-the-beast.com/v1/modpacks/public/modpack/$1" \
        | jq --exit-status 'select(.status == "success")'
}

# $1 = modpack info JSON payload
# rt = id of the latest public release, or '0' without one
query_latest_version_id() {
    echo "$1" | jq '[.versions[] | select((.type | ascii_downcase) == "release" and .private == false) | .id] | max // 0'
}

# $1 = modpack info JSON payload
# $2 = modpack version id
# rt = label of the version for the log
query_version_label() {
    local result
    result=$(echo "$1" | jq -r --arg id "$2" '.versions[] | select((.id | tostring) == $id) | .name')

    # A name only serves the log, so an installed version that the API dropped from its list still starts.
    if [ -z "${result}" ] && [ "$2" = "${local_version_id}" ] && [ "${needs_install}" = false ]; then
        result="unknown"
    fi

    if [ -z "${result}" ]; then
        echoerr "Failed to query version info. Please check if the modpack version id [${ansi_g}$2${ansi_rst}] is correct."
        return 1
    fi

    format_label "${result}" "$2"
}

# The manifest is the last file that the installer writes, and the installer itself is removed after its run. So an
# installer that is newer than the manifest has failed or was stopped.
#
# rt = versions whose installation did not finish
list_unfinished_versions() {
    local prefix="/var/lib/minecraft/serverinstall_${FTB_MODPACK_ID}_"

    local installer
    for installer in "${prefix}"*
    do
        if [ "${installer}" -nt /var/lib/minecraft/.manifest.json ]; then
            echo "${installer#"${prefix}"}"
        fi
    done
}

# Makes the manifest fit the files of the server after an installation that did not finish. The installer compares the
# manifest with the new version: it deletes the files that only the manifest names, and downloads the ones whose hash
# differs. So each file that the unfinished version changed, added or removed gets an empty hash here.
#
# $1 = unfinished version id
repair_manifest() {
    local manifest="/var/lib/minecraft/.manifest.json"

    # Without this list, each file counts as changed.
    local version_info
    if ! version_info=$(fetch_modpack_info "${FTB_MODPACK_ID}/$1" 3); then
        echoinfo "The FTB API has no list of the files of version [${ansi_g}$1${ansi_rst}]. Files that only this version has stay, so please check the 'mods' folder."
        version_info="{}"
    fi

    # The version '0' lets the installer compare the files also when it installs the version from before the update.
    # shellcheck disable=SC2016
    local filter='
        (.[0].files // []) as $installed
        | [.[1].files // [] | .[] | select(.clientonly | not) | {name, path, hash: .sha1}] as $unfinished
        | {
            id: $id,
            versionId: 0,
            installedVersionId: (.[0] | .installedVersionId // .versionId // 0),
            files: (
                $installed + $unfinished
                | group_by("\(.path)/\(.name)")
                | map(if length > 1 and .[0].hash == .[1].hash then .[0] else .[0] + {hash: ""} end)
            )
        }'

    { cat "${manifest}" 2> /dev/null || echo "{}"; echo "${version_info}"; } \
        | jq --slurp --argjson id "${FTB_MODPACK_ID}" "${filter}" > "${manifest}.new"

    # The unfinished installer has to stay newer than the manifest until an installation succeeds.
    touch --date "@0" "${manifest}.new"
    mv "${manifest}.new" "${manifest}"
}

# Images before v1.3.4 used an installer that kept its manifest in `version.json`. The FTB installer only reads
# `.manifest.json`, and without it an upgrade leaves each old mod next to the new one.
convert_version_json() {
    local source="/var/lib/minecraft/version.json"
    local manifest="/var/lib/minecraft/.manifest.json"

    # Some modpacks ship a `version.json` of their own, which has no ids.
    if [ -f "${manifest}" ] || ! jq --exit-status '(.parent | numbers) and (.id | numbers)' "${source}" > /dev/null 2>&1; then
        return 0
    fi

    jq '{
        id: .parent,
        versionId: .id,
        files: [.files[] | select(.clientonly | not) | {name, path, hash: .sha1}]
    }' "${source}" > "${manifest}.new"

    # An installer that is newer than the manifest marks an installation that did not finish.
    touch --reference "${source}" "${manifest}.new"
    mv "${manifest}.new" "${manifest}"
}

# Sets 'local_pack_id' and 'local_version_id', which are '0' without an installed modpack.
read_local_ids() {
    local manifest="/var/lib/minecraft/.manifest.json"

    if [ ! -f "${manifest}" ]; then
        local_pack_id=0
        local_version_id=0
    elif ! { read -r local_pack_id && read -r local_version_id; } \
        < <(jq ".id, (.installedVersionId // .versionId) | numbers" "${manifest}"); then
        echoerr "A modpack is already installed, but its '.manifest.json' could not be parsed."
        echoerr "Restore a backup into an empty folder. Without a backup, delete the file, set 'FTB_MODPACK_VERSION_ID' to the installed version and 'FORCE_REINSTALL' to '1', and retry."
        return 1
    fi
}

# $1 = modpack id
# $2 = modpack version id
get_and_run_installer() {
    local architecture="linux"
    if [ "$(uname -m)" != "x86_64" ]; then
        architecture="arm/linux"
    fi

    local pack_url="https://api.feed-the-beast.com/v1/modpacks/public/modpack/${1}/${2}/server/${architecture}"
    local pack_installer="/var/lib/minecraft/serverinstall_${1}_${2}"

    # A partial download must not end up in the volume, where it would mark an installation that did not finish.
    local download="/tmp/serverinstall"
    local content_type
    content_type=$(curl --fail --connect-timeout 30 --max-time 120 --retry 3 --retry-delay 5 --no-progress-meter -w '%{content_type}' -o "${download}" "${pack_url}")

    if [ "$content_type" != "application/octet-stream" ]; then
        echoerr "Failed to download the modpack installer. Unexpected response from server."

        if [ "$content_type" = "application/json" ]; then
            echoerr "$(jq -r '.message' "${download}")"
        fi

        return 1
    fi

    local unfinished_versions
    unfinished_versions=$(list_unfinished_versions)

    chmod +x "${download}"
    mv "${download}" "${pack_installer}"

    if [ -n "${unfinished_versions}" ]; then
        # The installer keeps a Java that it finds, also one that it has not extracted completely.
        rm -rf /var/lib/minecraft/jre
    fi

    local version
    for version in ${unfinished_versions}
    do
        # A repeated installation goes on where the unfinished one stopped.
        if [ "${version}" != "$2" ]; then
            echoinfo "The installation of version [${ansi_g}${version}${ansi_rst}] did not finish. The files that it changed are replaced."
            repair_manifest "${version}"
        fi
    done

    # Install- or update the modpack
    "${pack_installer}" --auto --force
    # A failed run for another version can have left its file behind as well.
    rm "/var/lib/minecraft/serverinstall_${1}_"*
}

locate_start_script() {
    local path="/var/lib/minecraft"

    # With both files present, `start.sh` is a leftover of the installer that images before v1.3.4 used. It still
    # launches the mod loader from before the upgrade that wrote `run.sh`.
    local name
    for name in run.sh start.sh
    do
        if [ -f "${path}/${name}" ]; then
            echo "${path}/${name}"
            return 0
        fi
    done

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

# rt = files in '/overlay' as sorted paths relative to that folder
list_overlay_files() {
    if [ ! -d /overlay ]; then
        return 0
    fi

    # A Kubernetes ConfigMap mount holds links, and keeps the files behind them in folders that start with '..'.
    # A broken link has to be on the list, so that the copy fails and names it. '-type f' would skip it.
    find -L /overlay -name '..*' -prune -o ! -type d ! -path "${removal_list}" -printf '%P\n' | sort
}

# rt = files of the modpack as sorted paths relative to the server folder
list_modpack_files() {
    jq -r '.files[] | "\(.path)/\(.name)" | gsub("/+"; "/") | ltrimstr("./")' /var/lib/minecraft/.manifest.json | sort
}

# rt = paths in the server folder that match a line in '/overlay/remove.txt'
list_unwanted_files() {
    if [ ! -f "${removal_list}" ]; then
        return 0
    fi

    local pattern
    awk '{ sub(/\r$/, "") } !/^[ \t]*(#|$)/' "${removal_list}" | while read -r pattern
    do
        # Many mods have brackets in their file name, so a bracket stands for itself here.
        compgen -G "${pattern//\[/\\[}" || true
    done
}

apply_overlay() {
    local overlay_files
    overlay_files=$(list_overlay_files)

    # Docker creates an empty folder for a missing bind mount source. Without the mods of the user, the server would
    # delete their blocks from the world.
    if [ -z "${overlay_files}" ] && [ ! -f "${removal_list}" ]; then
        return 0
    fi

    # A copy that left the overlay goes, because it can be another version of a mod in the overlay. A path of the modpack
    # stays, because the server would lack that file, and a reinstallation can have restored it.
    local stale_files=""
    if [ -f "${overlay_list}" ]; then
        stale_files=$(comm -23 "${overlay_list}" <(echo "${overlay_files}") | comm -23 - <(list_modpack_files))
    fi

    # On its own line, so that a list which cannot be read stops the start.
    local unwanted_files
    unwanted_files=$(list_unwanted_files)

    local file
    printf '%s\n' "${stale_files}" "${unwanted_files}" \
        | sort --unique \
        | comm -23 - <(echo "${overlay_files}") \
        | while IFS="" read -r file
    do
        # A pattern can match a folder, and a copy can have failed because a folder has the name of the file.
        if [ -f "${file}" ]; then
            rm --verbose -- "${file}"
        fi
    done

    # The list comes first, so that it also holds the files of a copy that fails halfway.
    echo "${overlay_files}" > "${overlay_list}"

    if [ -z "${overlay_files}" ]; then
        return 0
    fi

    local files
    mapfile -t files <<< "${overlay_files}"

    # With the mode of a read-only source, neither the server nor the next start could write to the copy.
    (cd /overlay && cp --no-preserve=mode --parents --target-directory=/var/lib/minecraft -- "${files[@]}")

    # Some modpacks ship a mod that replaces `server.properties` with this file on the first start of the server.
    if [ -f /overlay/server.properties ] && [ -f /var/lib/minecraft/default-server.properties ]; then
        cp /overlay/server.properties /var/lib/minecraft/default-server.properties
    fi

    echoinfo "Files copied from '${ansi_b}/overlay${ansi_rst}': ${#files[@]}"
}

# $1 = file
# $2 = key
# $3 = value
set_property() {
    local other_lines
    other_lines=$(sed --regexp-extended "/^\s*$2\s*[=:]/d" "$1")

    # Written in place, because a file that is a mount of its own cannot be replaced.
    printf "%s\n" "${other_lines}" "$2=$3" > "$1"
}

setup_rcon() {
    if [ "${ENABLE_RCON}" != 1 ]; then
        return 0
    fi

    local files=("/var/lib/minecraft/server.properties")
    if [ ! -f "${files[0]}" ]; then
        touch "${files[0]}"
    fi

    # Some modpacks ship a mod that replaces `server.properties` with this file on the first start of the server.
    if [ -f /var/lib/minecraft/default-server.properties ]; then
        files+=("/var/lib/minecraft/default-server.properties")
    fi

    local file
    for file in "${files[@]}"
    do
        # The password opens the console, so other users of the host must not read it.
        chmod o= "${file}" || echoinfo "Other users of the host may be able to read the RCON password in '${file}'."

        if ! grep --quiet '^enable-rcon=true' "${file}"; then
            set_property "${file}" enable-rcon true
        fi

        if ! grep --quiet --extended-regexp '^\s*rcon\.password\s*[=:]\s*\S' "${file}"; then
            set_property "${file}" rcon.password "$(od --address-radix=n --format=x1 --read-bytes=16 /dev/urandom | tr -d ' \n')"
        fi
    done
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

    target_pack_id="${FTB_MODPACK_ID}"
    target_version_id="${FTB_MODPACK_VERSION_ID:=0}"

    # Parse local modpack info

    # Release 1.4.2 can leave a part of an installer that it never ran, because it sets this bit after the download.
    find /var/lib/minecraft -maxdepth 1 -name "serverinstall_*" ! -perm /111 -delete

    convert_version_json
    read_local_ids

    if [ "${local_pack_id}" != 0 ] && [ "${local_pack_id}" != "${target_pack_id}" ]; then
        echoerr "A modpack is already installed, but the modpack id [${ansi_g}${local_pack_id}${ansi_rst}] does not" \
                "match the configured modpack id [${ansi_g}${target_pack_id}${ansi_rst}]."
        exit 1
    fi

    # Without a pinned version, an installed modpack keeps its version. From here on, '0' asks for the latest release.

    if [ "${target_version_id}" == 0 ] && [ "${AUTO_UPDATE}" != 1 ]; then
        target_version_id="${local_version_id}"
    fi

    needs_install=false
    if [ "${local_version_id}" == 0 ] || [ "${FORCE_REINSTALL}" == 1 ]; then
        needs_install=true
    # The installer deletes the files that change before it downloads the new ones, and a server without some of its mods
    # can damage the world.
    elif [ -n "$(list_unfinished_versions)" ]; then
        needs_install=true
    fi

    restore_user_jvm_args_file

    # Fetch modpack info

    retries=3
    if [ "${needs_install}" = false ] && [ "${target_version_id}" == "${local_version_id}" ]; then
        # The answer only adds names and a hint to the log, which is not worth a longer wait.
        retries=0
    fi

    if ! modpack_info=$(fetch_modpack_info "${target_pack_id}" "${retries}"); then
        if [ "${needs_install}" = true ] ||
           { [ "${target_version_id}" != 0 ] && [ "${target_version_id}" != "${local_version_id}" ]; }; then
            echoerr "Failed to fetch modpack info. Please check the modpack id [${ansi_g}${target_pack_id}${ansi_rst}] and the network connection."
            exit 1
        fi

        echoinfo "Failed to fetch modpack info. The installed version starts without a check for updates."

        # Without a list of versions, the installed one stays, and the log shows no names.
        modpack_info='{"name": "unknown", "versions": []}'
    fi

    modpack_label=$(format_label "$(echo "${modpack_info}" | jq -r '.name')" "${target_pack_id}")

    echo -e "Selected modpack ${modpack_label}"

    # Determine target version

    latest_version_id=$(query_latest_version_id "${modpack_info}")

    if [ "${target_version_id}" == 0 ]; then
        # The installed version can be newer than the latest release, as a beta or as a release that FTB withdrew.
        target_version_id=$((latest_version_id > local_version_id ? latest_version_id : local_version_id))

        if [ "${target_version_id}" == 0 ]; then
            echoerr "The selected modpack does not have a public release."
            exit 1
        fi
    fi

    target_version_label=$(query_version_label "${modpack_info}" "${target_version_id}")

    # Install or upgrade modpack

    if [ "${target_version_id}" -lt "${local_version_id}" ] && [ "${FORCE_REINSTALL}" != 1 ]; then
        local_version_label=$(query_version_label "${modpack_info}" "${local_version_id}")

        echoerr "Detected downgrade from version ${local_version_label} to ${target_version_label}."
        echoerr "To continue, set the 'FORCE_REINSTALL' environment variable to '1' and retry."
        exit 1
    elif [ "${needs_install}" = true ]; then
        echo -e "Installing modpack version ${target_version_label}"

        # The installer is only downloaded after this check, so an unfinished version marks files of an earlier try.
        if [ "${local_version_id}" == 0 ] && [ "${FORCE_REINSTALL}" != 1 ] &&
           [ -n "$(ls -A .)" ] && [ -z "$(list_unfinished_versions)" ]; then
            echoerr "The destination directory is not empty. Installing the modpack could lead to data loss."
            echoerr "To continue, set the 'FORCE_REINSTALL' environment variable to '1' and retry."
            exit 1
        fi

        get_and_run_installer "${target_pack_id}" "${target_version_id}"
    elif [ "${target_version_id}" -gt "${local_version_id}" ]; then
        local_version_label=$(query_version_label "${modpack_info}" "${local_version_id}")

        echo -e "Upgrading modpack from version ${local_version_label} to ${target_version_label}."

        get_and_run_installer "${target_pack_id}" "${target_version_id}"
    fi

    # Show info, if a newer version is available

    if [ "${target_version_id}" -lt "${latest_version_id}" ]; then
        echoinfo "A newer version $(query_version_label "${modpack_info}" "${latest_version_id}") is available."
    fi

    # Copy the overlay

    apply_overlay

    # Accept Mojang EULA

    # The server writes `eula=false` on a start without the option, and some modpacks ship a file that says the same.
    if [ "${ACCEPT_MOJANG_EULA:=0}" == 1 ] && ! grep -qs '^eula=true' eula.txt; then
        printf "eula=true\n" > eula.txt
    fi

    # Enable the remote console

    setup_rcon

    # Start modpack

    start_script=$(locate_start_script)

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

    echo -e "Starting modpack ${modpack_label} version ${target_version_label}"
fi

exec "$@"
