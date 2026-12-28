# Docker Minecraft FTB

A Docker image developed to launch Minecraft [FTB](https://www.feed-the-beast.com/) Modpack servers as safely, quickly and easily as
possible.

## Features

- Supports all "Feed The Beast" (FTB) [modpacks](https://www.feed-the-beast.com/modpacks?sort=featured)
- Configurable modpack versions
  - Allows pinning to a specific modpack version (see `FTB_MODPACK_VERSION_ID`)
  - Installs the latest version of the modpack, if no specific version is configured
- Supports automatic modpack upgrades on container start (see `AUTO_UPDATE`)
- Supports unattended installation (see `ACCEPT_MOJANG_EULA`)
- Keeps your own mods and config files across upgrades (see [Custom Mods and Configs](#custom-mods-and-configs))
- Supports configuration of user-defined JVM arguments as part of the container configuration (see `USER_JVM_ARGS`)
- Runs console commands from the shell or a script of the host (see `ENABLE_RCON`)
- Uses `root` only to set up the internal user and the owner of the files, and runs the installer and the server as an
  unprivileged user
  - Allows to customize the internal user (see `GID`/`UID`)
- Multi architecture support (`x86-64`/`amd64`, `aarch64`/`arm64`)

![Screenshot](./screenshot.png)

## Example

```bash
docker run -itd --name minecraft-ftb \
    -v "/docker_data/minecraft:/var/lib/minecraft" \
    -e "FTB_MODPACK_ID=126" \
    -e "ACCEPT_MOJANG_EULA=1" \
    -e "USER_JVM_ARGS=-Xms1G -Xmx4G" \
    -p "25565:25565" \
    --stop-timeout=60 \
    ghcr.io/flobernd/minecraft-ftb
```

## Docker Compose Example

```yaml
services:
  minecraft-ftb:
    image: ghcr.io/flobernd/minecraft-ftb:latest
    container_name: minecraft-ftb
    restart: unless-stopped
    tty: true
    stdin_open: true
    stop_grace_period: 1m
    environment:
      FTB_MODPACK_ID: 126
      ACCEPT_MOJANG_EULA: 1
      USER_JVM_ARGS: "-Xms1G -Xmx4G"
    volumes:
      - ./minecraft:/var/lib/minecraft:rw
    ports:
      - 25565:25565
```

## Custom Mods and Configs

Upgrades and reinstallations replace files of the modpack (see [Upgrades and Backups](#upgrades-and-backups)). To keep
your own mods and config files, put them into a folder and mount it at `/overlay`. On each start, the container copies
the files from there into the server folder `/var/lib/minecraft`, after it installed or upgraded the modpack.

The folder has the same structure as the server folder. For example, `/overlay/mods/mymod-1.0.jar` ends up as
`/var/lib/minecraft/mods/mymod-1.0.jar`. The internal `minecraft` user has to be able to read the files (see
`GID`/`UID`), otherwise the container stops with an error.

Docker:

```bash
docker run -itd --name minecraft-ftb \
    -v "/docker_data/minecraft:/var/lib/minecraft" \
    -v "/docker_data/overlay:/overlay:ro" \
    -e "FTB_MODPACK_ID=126" \
    -e "ACCEPT_MOJANG_EULA=1" \
    -p "25565:25565" \
    --stop-timeout=60 \
    ghcr.io/flobernd/minecraft-ftb
```

Docker Compose, in addition to the settings of the example above:

```yaml
services:
  minecraft-ftb:
    volumes:
      - ./minecraft:/var/lib/minecraft:rw
      - ./overlay:/overlay:ro
```

### Modpack Upgrades

A file from `/overlay` replaces the file of the modpack at the same path, also after an upgrade. Files with different
names stay next to each other, so check your mods after an upgrade.

### Replacing Mods

Most mods have their version in the file name, so your version of a mod ends up next to the one of the modpack. With
both in place, old versions of Forge do not start, and the other mod loaders use the newer one. To leave out the version
of the modpack, name its file in `/overlay/remove.txt`:

```text
# One file per line, relative to the server folder. A star stands for any text.
mods/mymod-*.jar
```

Each start removes the matching files and then copies your own, so a pattern with a star also covers the version that the
next upgrade of the modpack brings. To get a file of the modpack back, delete its line and reinstall the modpack as
described below.

### Removing Files

When you remove or rename a file in the folder, the next start removes the old copy from the server folder.

A copy that replaced a file of the modpack stays, because the server would lack that file otherwise. To get the original
file back, start the container once with `FORCE_REINSTALL` set to `1`. This has to be a reinstallation of the installed
version, because a change of the version only downloads the files that differ between the two versions.

If the folder is empty or not mounted, the start changes nothing and the copied files stay. Docker creates an empty
folder when the source of a bind mount does not exist, and a server that starts without its mods deletes their blocks
from the world. To remove the last file, name it in `/overlay/remove.txt`.

> [!WARNING]
> Do not put files into the folder that the server changes itself, such as the world, `ops.json` or `whitelist.json`.
> Each start overwrites them with your copy, and the changes of the server are lost. The server also stores
> `/whitelist on` in `server.properties`. If that file is in the folder, set `white-list=true` there instead.

## Notes

> [!WARNING]
> The container does not start without a TTY. Please pass the `--tty`/`-t` switch (Docker) or use `tty: true` (Docker
> Compose).

> [!WARNING]
> It is strongly recommended to set the `stop-timeout` (Docker) / `stop_grace_period` (Docker Compose) to at least `60` seconds to avoid
> data loss when stopping the container.

> [!NOTE]
> It is recommended to pass the `--interactive`/`-i` switch (Docker) or use `stdin_open: true` (Docker Compose) to be able to use the
> server console after attaching to the container.
>
> `docker attach minecraft-ftb` opens the console, and `Ctrl-P` followed by `Ctrl-Q` leaves it. `Ctrl-C` stops the
> server, and a restart policy like `unless-stopped` then starts it again.

## Health

The container has a health check that tests whether the server listens on its port. The `STATUS` column of `docker ps`
shows the state, and this command prints it alone:

```bash
docker inspect --format '{{.State.Health.Status}}' minecraft-ftb
```

- `starting`: The modpack installs or the server boots. Failed checks do not count in the first 30 minutes.
- `healthy`: The server listens on its port.
- `unhealthy`: Three checks in a row failed, after the server was `healthy` or after the first 30 minutes. The state
  returns to `healthy` as soon as a check succeeds.

## Environment

The server also gets each other variable of the container, for example `TZ=Europe/Berlin` for the time zone. Mods can
read them, so do not pass a secret this way.

### `FTB_MODPACK_ID`

The FTB modpack ID (*required*).

> [!NOTE]
> The modpack ID and the ID of the latest version are displayed on the right-hand side of the modpack info page. For
> example, the [Direwolf20 1.21 modpack](https://www.feed-the-beast.com/modpacks/126-ftb-presents-direwolf20-121) has
> the ID `126`.

### `FTB_MODPACK_VERSION_ID`

The FTB modpack version ID.

If the configured version is higher than the version already installed, the modpack is upgraded on the next start, even
if `AUTO_UPDATE` is not set (see [Upgrades and Backups](#upgrades-and-backups)).

> [!NOTE]
> If the configured version is lower than the version already installed, the container will fail to start with an error,
> unless `FORCE_REINSTALL` is set to `1`.

The modpack info page only displays the ID of the latest version. To list all versions of a modpack, query the FTB API
with the modpack ID:

```bash
curl -s "https://api.feed-the-beast.com/v1/modpacks/public/modpack/126" \
    | jq -r '.versions[] | "\(.id) \(.name) \(.type)"'
```

Default: Latest version of the configured modpack for a new installation. An installed server keeps its version, unless
`AUTO_UPDATE` is set to `1`.

### `ACCEPT_MOJANG_EULA`

Set `1` to automatically agree to the [Mojang EULA](https://www.minecraft.net/en-us/eula).

This option enables unattended installation. Without it, the server writes `eula.txt` on its first start and exits, and
a restart policy such as `unless-stopped` repeats that. To accept the EULA later, set this option to `1` and recreate
the container, or change `eula.txt` in the volume to `eula=true` as root and start the container again.

Default: `0`.

### `USER_JVM_ARGS`

Optional, user-defined JVM arguments.

The container adds them to the arguments of the modpack, and they win where both set the same option. This works with
each modpack. The container changes no file for it, so the values of the modpack apply again when you remove the option.

Use the `-Xms` switch to configure the minimum amount of memory used by the JVM. `-Xms1G` sets the minimum amount of memory to 1 GB.
The `M` suffix can be used to specify the amount of memory in megabytes instead of gigabytes.

Use the `-Xmx` switch to configure the maximum amount of memory used by the JVM. `-Xmx4G` sets the maximum amount of memory to 4 GB.
The `M` suffix can be used to specify the amount of memory in megabytes instead of gigabytes.

To specify multiple arguments, combine them with spaces: `-Xms1G -Xmx4G`. Put quotes around a value that contains a
space: `-e 'USER_JVM_ARGS=-Xmx4G -Dname="My Server"'`.

> [!NOTE]
> Java gets the arguments through the environment variable `_JAVA_OPTIONS` and prints them at the start of the server
> (`Picked up _JAVA_OPTIONS: ...`). This variable has a few limits:
>
> - `-Xss` does not reach the thread that Java names `main`. It does reach the `Server thread`, which runs the game.
> - `-XX:MaxRAMPercentage` has no effect, because each modpack sets `-Xmx`. Use `-Xmx` instead.
> - An option such as `--add-opens` needs an `=` before its value: `--add-opens=java.base/java.lang=ALL-UNNAMED`.
> - Java 8, which most modpacks for Minecraft 1.16.5 or older use, reads 1023 characters at most. The container stops
>   with an error when the value is longer.
> - Options of the `java` command itself, such as `-server` or `@file`, stop the server with `Unrecognized option`.

Default: *none*

### `AUTO_UPDATE`

Set `1` to automatically update the modpack to the latest public release when the container is started.

The update never installs a lower version than the installed one. This option has no effect, if `FTB_MODPACK_VERSION_ID`
is set.

An installed server also starts, if the FTB API is not available. Only `FORCE_REINSTALL`, a change of
`FTB_MODPACK_VERSION_ID` and an update that did not finish need the API.

> [!WARNING]
> With this option, any start of the container can upgrade the modpack. Please read
> [Upgrades and Backups](#upgrades-and-backups) first.

Default: `0`

### `FORCE_REINSTALL`

Set `1` to force a reinstallation of the modpack when the container is started.

> [!WARNING]
> A reinstallation replaces files of the modpack, including config files that you edited. Remove this option after the
> start that needed it. Otherwise, each start reinstalls the modpack, which also slows down the start significantly.

Default: `0`

### `ENABLE_RCON`

Set `1` to enable RCON, the remote console of Minecraft. The `rcon` script in the container then sends a command to the
server and prints the answer:

```bash
docker exec minecraft-ftb rcon say hello
```

Without a command, it reads commands line by line until the input ends (`Ctrl-D` in a terminal):

```bash
docker exec -it minecraft-ftb rcon
```

The script exits with `1`, if RCON is not enabled, if the server does not listen yet or if the login fails. RCON does
not report whether a command was successful, so the script exits with `0` after an unknown command and prints the
message of the server. Older versions of Minecraft join the lines of an answer, for example of `help`, without line
breaks.

The option sets `enable-rcon=true` in the `server.properties` file. If the file has no `rcon.password`, the container
sets a random one. A password and a port (`rcon.port`) that you set yourself stay as they are. In both cases, the
container removes the access of other users of the host to the file.

> [!WARNING]
> Other containers in the same Docker network and each user of the host can reach the RCON port (`25575` by default), and
> the password is the only protection. Do not publish this port, because RCON is not encrypted and `docker exec` works
> without it. If a program on the host needs a fixed port, use `-p 127.0.0.1:25575:25575`.

> [!WARNING]
> Minecraft 1.12 and older runs a command from RCON next to its main thread. `save-all` can then skip a part of the world
> and still answer `Saved the world`. Stop the container for a backup (see
> [Upgrades and Backups](#upgrades-and-backups)).

> [!NOTE]
> With `0`, the container does not change the `server.properties` file. To turn RCON off again, also set
> `enable-rcon=false` in this file.

Default: `0`

### `GID`

The `GID` of the internal `minecraft` group.

Each ID except `0` works, also one that Debian uses itself, such as `100` for the group `users`.

Default: `99`

### `UID`

The `UID` of the internal `minecraft` user.

Each ID except `0` works.

> [!NOTE]
> The container gives all files in `/var/lib/minecraft` to this user and the group from `GID` on each start. An existing
> server therefore keeps working after a change of the two IDs.

Default: `99`

## Running without `root`

To start the container without `root`, pass the `--user <uid>:<gid>` switch (Docker) or use `user: "<uid>:<gid>"`
(Docker Compose). The container then ignores `GID` and `UID` and does not change the owner of any file.

> [!WARNING]
> The folder that is mounted to `/var/lib/minecraft` must exist before the first start and must be writable for that
> user. Docker creates missing folders and new volumes as `root`, and the installation fails in them. For an existing
> server, give all files to that user first: `sudo chown -R <uid>:<gid> /docker_data/minecraft`.

## Reducing Capabilities

The container needs four of the capabilities that Docker gives it by default. To take the others away, add these
switches:

```bash
--cap-drop ALL --cap-add CHOWN --cap-add DAC_OVERRIDE --cap-add SETGID --cap-add SETUID
```

With `--user`, `--cap-drop ALL` alone is enough.

## Upgrades and Backups

An upgrade replaces or removes each modpack file that changed between the two versions, even if you edited it. Files in
the `/overlay` folder keep your changes (see [Custom Mods and Configs](#custom-mods-and-configs)).

Back up the folder that is mounted to `/var/lib/minecraft` before an upgrade. With the folder of the Docker example, and
with an archive that other users of the host cannot read:

```bash
docker stop minecraft-ftb
(umask 077 && sudo tar -C /docker_data -czf minecraft-backup.tar.gz minecraft)
docker start minecraft-ftb
```

If an upgrade fails, the next start repeats it. To go back instead, set `FTB_MODPACK_VERSION_ID` to the version from
before the upgrade. The container does not start the server until one of them has succeeded, because mods can be missing.

A downgrade with `FORCE_REINSTALL` does not convert the world back to the older version. Restore the backup instead. Move
the folder away first, because files of the newer version would stay next to the restored ones:

```bash
docker stop minecraft-ftb
sudo mv /docker_data/minecraft /docker_data/minecraft-old
sudo tar -C /docker_data -xzf minecraft-backup.tar.gz
```

Then recreate the container with `FTB_MODPACK_VERSION_ID` set to the version of the backup.

Use a separate folder for each modpack. The container does not start, if the folder contains another modpack.

## License

Docker Minecraft FTB is licensed under the MIT license.
