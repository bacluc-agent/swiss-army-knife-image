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

# doks-debug parity: plain bash, no entrypoint.
CMD ["/bin/bash"]
