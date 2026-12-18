# Maintained swiss-army-knife debug container, successor of
# ghcr.io/digitalocean-packages/doks-debug. Base: Debian 13 (trixie), same
# distro as doks-debug so its toolset installs unchanged.
FROM debian:trixie AS clients
RUN test "$(dpkg --print-architecture)" = amd64 || (echo "This image supports amd64 only" >&2; exit 1)
# renovate: datasource=github-releases depName=mongodb-js/mongosh
ARG MONGOSH_VERSION=2.14.4
# shortcut: mongodb-database-tools ships no GitHub releases; bump
# MONGODB_DATABASE_TOOLS_VERSION manually from repo.mongodb.org when Renovate
# coverage for it is needed.
ARG MONGODB_DATABASE_TOOLS_VERSION=100.20.1
# renovate: datasource=github-releases depName=rabbitmq/rabbitmqadmin-ng
ARG RABBITMQADMIN_VERSION=2.35.0
# pgbench: the client package has no pgbench; extract it from the
# postgresql-18 server deb instead of installing the server.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      gnupg \
 && curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor -o /usr/share/keyrings/pgdg.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/pgdg.gpg] http://apt.postgresql.org/pub/repos/apt trixie-pgdg main" > /etc/apt/sources.list.d/pgdg.list \
 && curl -fsSL https://pgp.mongodb.com/server-9.asc | gpg --dearmor -o /usr/share/keyrings/mongodb-server-9.gpg \
 && echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-9.gpg arch=amd64 ] https://repo.mongodb.org/apt/debian trixie/mongodb-org/9.0 main" > /etc/apt/sources.list.d/mongodb-org-9.0.list \
 && apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      postgresql-client-18 \
      default-mysql-client \
      redis-tools \
      kcat \
      mongodb-mongosh="$MONGOSH_VERSION" \
      mongodb-database-tools="$MONGODB_DATABASE_TOOLS_VERSION" \
 && apt-get download postgresql-18 \
 && dpkg-deb -x postgresql-18_*.deb /tmp/pgdeb \
 && install -D -m755 /tmp/pgdeb/usr/lib/postgresql/18/bin/pgbench /usr/lib/postgresql/18/bin/pgbench \
 && rm -rf /tmp/pgdeb postgresql-18_*.deb \
 && curl -fsSL -o /usr/local/bin/rabbitmqadmin \
      "https://github.com/rabbitmq/rabbitmqadmin-ng/releases/download/v${RABBITMQADMIN_VERSION}/rabbitmqadmin-${RABBITMQADMIN_VERSION}-x86_64-unknown-linux-gnu" \
 && chmod 0755 /usr/local/bin/rabbitmqadmin \
 && mkdir -p /out/bin /out/lib \
 && for b in /usr/lib/postgresql/18/bin/psql /usr/lib/postgresql/18/bin/pg_dump /usr/lib/postgresql/18/bin/pg_restore /usr/lib/postgresql/18/bin/pgbench /usr/lib/postgresql/18/bin/pg_isready /usr/bin/mysql /usr/bin/mysqldump /usr/bin/redis-cli /usr/bin/kcat /usr/bin/mongosh /usr/bin/mongodump /usr/bin/mongorestore /usr/local/bin/rabbitmqadmin; do cp -L "$b" /out/bin/; done \
 && cp -L /usr/lib/mongosh_crypt_v1.so /out/lib/mongosh_crypt_v1.so \
 && mkdir -p /out/lib/mariadb3/plugin && cp -L /usr/lib/x86_64-linux-gnu/libmariadb3/plugin/*.so /out/lib/mariadb3/plugin/ \
 && ldd /out/bin/* /out/lib/mariadb3/plugin/*.so 2>/dev/null | awk '/=> \/|=> \//{print $3}' | sort -u | while read -r lib; do base=$(basename "$lib"); case "$base" in libc.so.*|libm.so.*|libdl.so.*|libpthread.so.*|librt.so.*|ld-linux*) ;; *) [ -f "$lib" ] && cp -L "$lib" /out/lib/ 2>/dev/null || true ;; esac; done

FROM debian:trixie
RUN test "$(dpkg --print-architecture)" = amd64 || (echo "This image supports amd64 only" >&2; exit 1)

# doks-debug toolset. Debian-native packages are deliberately NOT pinned:
# they float with trixie security updates (like every Debian package).
# gzip/bash are Essential and already in the base image.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      atop \
      bash-completion \
      bind9-dnsutils \
      bind9-host \
      bpftool \
      ca-certificates \
      conntrack \
      curl \
      dirmngr \
      dsniff \
      gnupg \
      groff-base \
      htop \
      httping \
      inetutils-telnet \
      iproute2 \
      iptables \
      iputils-ping \
      jq \
      lsof \
      man-db \
      manpages \
      mtr-tiny \
      ncat \
      net-tools \
      nftables \
      openssl \
      pcp \
      perl \
      procps \
      psmisc \
      python3 \
      python3-pcp \
      screen \
      sqv \
      strace \
      tar \
      tcpdump \
      telnet \
      termshark \
      traceroute \
      tshark \
      vim \
      wget \
      xdp-tools \
      xxd \
 && cd /var/lib/pcp/pmns && ./Rebuild \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*
# pcp PMNS rebuild above: pcp's live tools (dstat & friends) are broken in a
# fresh container because /var/lib/pcp/pmns/root is never generated.

# crictl was in doks-debug at /usr/local/bin; tarball from cri-tools.
# renovate: datasource=github-releases depName=kubernetes-sigs/cri-tools
ARG CRICTL_VERSION=1.31.1
RUN curl -fsSL \
      "https://github.com/kubernetes-sigs/cri-tools/releases/download/v${CRICTL_VERSION}/crictl-v${CRICTL_VERSION}-linux-amd64.tar.gz" \
      -o /tmp/crictl.tar.gz \
 && tar -xzf /tmp/crictl.tar.gz -C /usr/local/bin crictl \
 && rm /tmp/crictl.tar.gz

COPY --from=clients /out/bin/ /usr/local/bin/
COPY --from=clients /out/lib/ /usr/local/lib/db-clients/
RUN echo /usr/local/lib/db-clients > /etc/ld.so.conf.d/db-clients.conf && ldconfig \
 && ln -s /usr/local/lib/db-clients/mongosh_crypt_v1.so /usr/lib/mongosh_crypt_v1.so \
 && mkdir -p /usr/lib/x86_64-linux-gnu/libmariadb3 \
 && ln -s /usr/local/lib/db-clients/mariadb3/plugin /usr/lib/x86_64-linux-gnu/libmariadb3/plugin

# doks-debug parity: plain bash, no entrypoint.
CMD ["/bin/bash"]
