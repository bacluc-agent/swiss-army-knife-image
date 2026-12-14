# Swiss army knife debug image

A maintained debug container for VSHN engineers and friends: the successor of
DigitalOcean's `ghcr.io/digitalocean-packages/doks-debug` container, which is no
longer maintained. It runs the full doks-debug toolset on Debian 13 (trixie) —
the same distro doks-debug used, so the toolset installs unchanged — and is
published publicly so other teams can use it too. Like doks-debug it starts a
plain bash with no entrypoint.

## Usage

Attach it to any Kubernetes pod as a debug container, or run it standalone:

```bash
kubectl debug -it <pod> --image=ghcr.io/bacluc-agent/swiss-army-knife-image:latest
docker run -it --rm ghcr.io/bacluc-agent/swiss-army-knife-image:latest
```

## Tools

- **DNS**: `dig` `host` `nslookup` `nsupdate` `delv` `mdig`
- **Network/IP**: `ip` `ss` `ifconfig` `netstat` `route` `arp` `ping` `ping6` `mtr` `traceroute` `traceroute6` `telnet` `nc` `ncat` `httping` `lft` `tcptraceroute` `conntrack` `iptables` `nft` `bridge` `tc` `bpftool` `xdp-loader` `xdpdump`
- **Packet capture**: `tcpdump` `tshark` `termshark` `dumpcap` `editcap` `capinfos` `mergecap` `text2pcap` `rawshark`
- **dsniff suite**: `arpspoof` `dnsspoof` `macof` `urlsnarf` `tcpkill` `tcpnice` `sshmitm` `webmitm`
- **HTTP/TLS**: `curl` `wget` `wcurl` `openssl` `sqv` `gpg`
- **System/debug**: `strace` `lsof` `ps` `top` `free` `vmstat` `htop` `atop` `pcp` `dstat` `screen` `vim` `man` `groff` `bash` (with completion) `tar` `gzip` `xxd` `jq` `python3` `perl`
- **Container runtime**: `crictl`
- PostgreSQL 18 clients (`psql` `pg_dump` `pg_restore` `pgbench`) and `libpq.so.5` are copied from the `postgres:18-trixie` build stage; Debian's client package ships no `pgbench`.
- **DB & messaging**: `psql` `pg_dump` `pg_restore` `pgbench` (PostgreSQL 18 client), `mysql` `mysqldump` (MariaDB client), `mongosh` `mongodump` `mongorestore`, `redis-cli`, `rabbitmqadmin` (v2 native binary), `kcat`

The canonical list lives in [`test/tools.txt`](test/tools.txt): one tool per
line with the exact flag CI executes (a bare name means a presence-only
check). CI builds the image and fails the build if any tool is missing or if
its version/help invocation does not exit 0.

## Where versions come from

- Debian-native tools are **not pinned**: they float with trixie security
  updates, like every Debian package.
- `crictl` is pinned via `ARG CRICTL_VERSION` in the
  [`Containerfile`](Containerfile), with a Renovate annotation.
- The DB/messaging clients `mongosh` and `rabbitmqadmin` are pinned via
  `ARG`s in the [`Containerfile`](Containerfile), with Renovate annotations;
  the MongoDB database tools ship no GitHub releases and are bumped manually
  (see the `shortcut:` comment in the `Containerfile`).
- [Renovate](renovate.json) keeps the pins fresh: 14-day minimum release age,
  patch and minor bumps automerge, major bumps get a labeled PR.

## Releases and tags

- A pull request labeled `bump:patch`, `bump:minor` or `bump:major` gets a
  `vX.Y.Z` tag pushed on merge (the `Autorelease` workflow via
  [pr-label-tag-action](https://github.com/projectsyn/pr-label-tag-action)).
- The release workflow then builds `linux/amd64` and pushes
  image tags: `sha` (every push), `nightly` (pushes to `main`), the semver tag
  and `latest` (`v*` tags).
- Every `v*` tag also gets a GitHub Release with auto-generated notes.
- Renovate labels its dependency PRs `dependency`.

## Development

```bash
docker compose up --build --abort-on-container-exit --exit-code-from swiss-army-knife
```

builds the image and runs the full smoke test plus round trips (query, dump
and restore) against disposable `postgres`/`mysql`/`mongo`/`redis`/`rabbitmq`/
`kafka` compose services — well-known test-only credentials, no secrets.

## License

MIT — see [LICENSE](LICENSE).
