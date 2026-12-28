FROM debian:trixie-slim

# Environment

ENV UID=99
ENV GID=99
ENV FTB_MODPACK_ID=0
ENV FTB_MODPACK_VERSION_ID=0
ENV ACCEPT_MOJANG_EULA=0
ENV USER_JVM_ARGS=""
ENV AUTO_UPDATE=0
ENV FORCE_REINSTALL=0

# Set up runtime dependencies

# hadolint ignore=DL3008
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        dumb-init \
        jq \
    ; \
    rm -rf /var/lib/apt/lists/*; \
    mkdir /var/lib/minecraft

# Entrypoint config

STOPSIGNAL SIGINT

COPY docker-entrypoint.sh docker-healthcheck.sh /usr/local/bin/

# The start period covers the installation of a large modpack and the boot of the server. The first success ends it.
HEALTHCHECK --interval=30s --timeout=5s --start-period=30m --retries=3 \
    CMD ["docker-healthcheck.sh"]
# A start script can run Java as the child of a shell, so the stop signal has to go to the whole process group. SIGTERM
# becomes SIGINT, because a shell waits for Java after SIGINT and ends at once on SIGTERM, before the server has saved.
ENTRYPOINT ["dumb-init", "--rewrite", "15:2", "--", "docker-entrypoint.sh"]

WORKDIR /var/lib/minecraft

CMD ["/var/lib/minecraft/start.sh"]
