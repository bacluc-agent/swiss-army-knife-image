#!/bin/bash
# Round-trip test for PR 2 db/messaging clients.
# Runs INSIDE the built image, against compose services on the same network.
set -euo pipefail
fail() { echo "FAIL: $*" >&2; exit 1; }
log() { echo "== $* =="; }
try() { # try <max_tries> <desc> cmd...
  local n="$1" d="$2"; shift 2
  for i in $(seq 1 "$n"); do if "$@" >/dev/null 2>&1; then return 0; fi; sleep 2; done
  fail "service never became ready: $d"
}

log "smoke: full tool list via test/smoke-test.sh"
bash /test/smoke-test.sh

log "postgres: query, pg_dump/pg_restore round trip, pgbench"
export PGPASSWORD=test
try 30 "postgres" pg_isready -h postgres -U postgres
psql -h postgres -U postgres -d postgres -v ON_ERROR_STOP=1 \
  -c 'DROP TABLE IF EXISTS t' -c 'CREATE TABLE t (x int)' -c 'INSERT INTO t VALUES (42)'
pg_dump -h postgres -U postgres -Fc -d postgres -f /tmp/dump.pg
psql -h postgres -U postgres -d postgres -c 'DROP DATABASE IF EXISTS restored' -c 'CREATE DATABASE restored'
pg_restore -h postgres -U postgres -d restored /tmp/dump.pg
row=$(psql -h postgres -U postgres -tA -d restored -c 'SELECT x FROM t')
[ "$row" = "42" ] || fail "pg_restore round trip (got '$row')"
pgbench -h postgres -U postgres -i -s 1 -q postgres
pgbench -h postgres -U postgres -c 1 -t 2 postgres >/dev/null
echo "postgres OK"

log "mysql (Debian client is MariaDB) -> mysql:8.4 server"
# --skip-ssl: MariaDB client rejects MySQL's auto-generated self-signed TLS certs
try 60 "mysql" mysql --skip-ssl -h mysql -u root -proot -e 'SELECT 1'
mysql --skip-ssl -h mysql -u root -proot -e \
  'CREATE DATABASE IF NOT EXISTS t; CREATE TABLE t.t (x INT); INSERT INTO t.t VALUES (42); SELECT x FROM t.t'
mysqldump --skip-ssl -h mysql -u root -proot t > /tmp/t.sql
grep -q 'INSERT INTO `t`' /tmp/t.sql || fail "mysqldump"
echo "mysql OK"

log "mongo: mongosh ping/insert, mongodump/mongorestore round trip"
try 30 "mongo" mongosh --quiet "mongodb://mongo:27017/test" --eval 'db.runCommand({ping:1}).ok'
mongosh --quiet "mongodb://mongo:27017/test" --eval 'db.t.drop(); db.t.insertOne({x:42})'
mongodump --uri "mongodb://mongo:27017/test" -o /tmp/mdump >/dev/null
mongorestore --uri "mongodb://mongo:27017" --nsFrom 'test.*' --nsTo 'restored.*' --drop /tmp/mdump >/dev/null
row=$(mongosh --quiet "mongodb://mongo:27017/restored" --eval 'db.t.findOne().x')
[ "$row" = "42" ] || fail "mongorestore round trip (got '$row')"
echo "mongo OK"

log "redis: set/get"
try 30 "redis" redis-cli -h redis ping
redis-cli -h redis set roundtrip v >/dev/null
[ "$(redis-cli -h redis get roundtrip)" = "v" ] || fail "redis get"
echo "redis OK"

log "rabbitmq: rabbitmqadmin v2 (syntax: 'queues list', NOT v1 'list queues')"
try 60 "rabbitmq management api" rabbitmqadmin --non-interactive -H rabbitmq -u test -p test queues list
rabbitmqadmin --non-interactive -H rabbitmq -u test -p test queues declare \
  --name roundtrip.test --type classic --durable true >/dev/null
rabbitmqadmin --non-interactive -H rabbitmq -u test -p test queues list | tee /tmp/queues.txt >/dev/null
grep -q 'roundtrip.test' /tmp/queues.txt || fail "declared queue not listed"
echo "rabbitmq OK"

log "kafka: kcat -L against single-node KRaft broker"
try 60 "kafka broker" kcat -L -b kafka:9092
kcat -L -b kafka:9092 | head -8
kcat -L -b kafka:9092 >/dev/null || fail "kcat -L"
echo "kafka OK"

echo "ALL ROUND TRIPS PASSED"
