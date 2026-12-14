# Maintained swiss-army-knife debug container, successor of
# ghcr.io/digitalocean-packages/doks-debug. Base: Debian 13 (trixie), same
# distro as doks-debug so its toolset installs unchanged.
FROM postgres:18-trixie AS pg
# Debian's client package has no pgbench; copy pg 18 binaries + matching libpq
# from this stage instead of extracting the server deb.

FROM debian:trixie AS clients
# renovate: datasource=github-releases depName=mongodb-js/mongosh
ARG MONGOSH_VERSION=2.14.4
# shortcut: mongodb-database-tools ships no GitHub releases; bump
# MONGODB_DATABASE_TOOLS_VERSION manually from repo.mongodb.org when Renovate
# coverage for it is needed.
ARG MONGODB_DATABASE_TOOLS_VERSION=100.20.1
# renovate: datasource=github-releases depName=rabbitmq/rabbitmqadmin-ng
ARG RABBITMQADMIN_VERSION=2.35.0
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      gnupg \
 && curl -fsSL https://pgp.mongodb.com/server-9.asc | gpg --dearmor -o /usr/share/keyrings/mongodb-server-9.gpg \
 && echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-9.gpg arch=amd64 ] https://repo.mongodb.org/apt/debian trixie/mongodb-org/9.0 main" > /etc/apt/sources.list.d/mongodb-org-9.0.list \
 && apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      mongodb-mongosh="$MONGOSH_VERSION" \
      mongodb-database-tools="$MONGODB_DATABASE_TOOLS_VERSION" \
 && curl -fsSL -o /usr/local/bin/rabbitmqadmin \
      "https://github.com/rabbitmq/rabbitmqadmin-ng/releases/download/v${RABBITMQADMIN_VERSION}/rabbitmqadmin-${RABBITMQADMIN_VERSION}-x86_64-unknown-linux-gnu" \
 && chmod 0755 /usr/local/bin/rabbitmqadmin

FROM debian:trixie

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

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      default-mysql-client \
      redis-tools \
      kcat \
      libgssapi-krb5-2 \
      libldap2 \
      liblz4-1 \
      libreadline8t64 \
      libxxhash0 \
      libzstd1 \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

COPY --from=pg \
  /usr/lib/postgresql/18/bin/psql \
  /usr/lib/postgresql/18/bin/pg_dump \
  /usr/lib/postgresql/18/bin/pg_restore \
  /usr/lib/postgresql/18/bin/pgbench \
  /usr/lib/postgresql/18/bin/pg_isready \
  /usr/local/bin/
COPY --from=pg /usr/lib/x86_64-linux-gnu/libpq.so.5 /usr/lib/x86_64-linux-gnu/libpq.so.5
COPY --from=clients /usr/bin/mongo* /usr/bin/
COPY --from=clients /usr/bin/bsondump /usr/bin/bsondump
COPY --from=clients /usr/lib/mongosh_crypt_v1.so /usr/lib/mongosh_crypt_v1.so
COPY --from=clients /usr/local/bin/rabbitmqadmin /usr/local/bin/rabbitmqadmin
RUN ldconfig

# doks-debug parity: plain bash, no entrypoint.
CMD ["/bin/bash"]
