# Maintained swiss-army-knife debug container, successor of
# ghcr.io/digitalocean-packages/doks-debug. Base: Debian 13 (trixie), same
# distro as doks-debug so its toolset installs unchanged.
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

# crictl was in doks-debug at /usr/local/bin; per-arch tarball from cri-tools.
# renovate: datasource=github-releases depName=kubernetes-sigs/cri-tools
ARG CRICTL_VERSION=1.31.1
ARG TARGETARCH
RUN curl -fsSL \
      "https://github.com/kubernetes-sigs/cri-tools/releases/download/v${CRICTL_VERSION}/crictl-v${CRICTL_VERSION}-linux-${TARGETARCH}.tar.gz" \
      -o /tmp/crictl.tar.gz \
 && tar -xzf /tmp/crictl.tar.gz -C /usr/local/bin crictl \
 && rm /tmp/crictl.tar.gz

# DB and messaging clients, Debian-native where possible (not pinned: they
# float with trixie). pgbench: postgresql-contrib no longer exists in trixie
# and the binary lives in the postgresql-17 server package; extract only
# pgbench instead of installing the server (+~127MB libllvm19).
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      postgresql-client-17 \
      default-mysql-client \
      redis-tools \
      kcat \
 && mkdir -p /etc/postgresql-common \
 && printf '[create_main_cluster]\ncreate_main_cluster = false\n' > /etc/postgresql-common/createcluster.conf \
 && apt-get download postgresql-17 \
 && dpkg-deb -x postgresql-17_*.deb /tmp/pgdeb \
 && install -D -m755 /tmp/pgdeb/usr/lib/postgresql/17/bin/pgbench /usr/lib/postgresql/17/bin/pgbench \
 && rm -rf /tmp/pgdeb /postgresql-17_*.deb \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# mongosh + database tools from mongodb.org. The trixie index ships both for
# amd64 but database-tools only for amd64; arm64 database-tools comes from
# the Ubuntu noble index of the same version (deps work on trixie).
# renovate: datasource=github-releases depName=mongodb-js/mongosh
ARG MONGOSH_VERSION=2.14.4
# shortcut: mongodb-database-tools ships no GitHub releases; bump
# MONGODB_DATABASE_TOOLS_VERSION manually from repo.mongodb.org (amd64 and
# arm64 indexes move in lockstep), when Renovate coverage for it is needed
ARG MONGODB_DATABASE_TOOLS_VERSION=100.20.1
RUN curl -fsSL https://pgp.mongodb.com/server-9.asc | gpg --dearmor -o /usr/share/keyrings/mongodb-server-9.gpg \
 && echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-9.gpg arch=amd64,arm64 ] https://repo.mongodb.org/apt/debian trixie/mongodb-org/9.0 main" > /etc/apt/sources.list.d/mongodb-org-9.0.list \
 && echo "deb [ signed-by=/usr/share/keyrings/mongodb-server-9.gpg arch=arm64 ] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/9.0 multiverse" > /etc/apt/sources.list.d/mongodb-org-9.0-arm64.list \
 && apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      mongodb-mongosh="$MONGOSH_VERSION" \
      mongodb-database-tools="$MONGODB_DATABASE_TOOLS_VERSION" \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*
# shortcut: on arm64 the noble index also offers mongodb-mongosh; if its
# version ever diverges from trixie's, pin the mongosh apt candidate per arch

# rabbitmqadmin v2 is a self-contained native binary from GitHub releases
# (v1 needed Python; the issue text assumed v1's deps — not needed anymore).
# renovate: datasource=github-releases depName=rabbitmq/rabbitmqadmin-ng
ARG RABBITMQADMIN_VERSION=2.35.0
RUN set -eu; \
    case "${TARGETARCH}" in \
      amd64) triple=x86_64-unknown-linux-gnu ;; \
      arm64) triple=aarch64-unknown-linux-gnu ;; \
      *) echo "unsupported TARGETARCH ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o /usr/local/bin/rabbitmqadmin \
      "https://github.com/rabbitmq/rabbitmqadmin-ng/releases/download/v${RABBITMQADMIN_VERSION}/rabbitmqadmin-${RABBITMQADMIN_VERSION}-${triple}" \
 && chmod 0755 /usr/local/bin/rabbitmqadmin

# doks-debug parity: plain bash, no entrypoint.
CMD ["/bin/bash"]
