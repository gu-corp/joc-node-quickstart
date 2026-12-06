#!/bin/sh
set -e

# JOC testnet execution layer: chainId is 10081 but the geth network id is 361257328 (per official docs).
# Proof of stake after the merge (TTD 31123684): geth follows the head
# only while the beacon node (joct-lighthouse) drives it over the Engine API.
NETWORKID=361257328
# Official bootnodes from japan-open-chain/testnet metadata/enodes.yaml (verified current as of Dec 2026) — override via BOOTNODES in .env
DEFAULT_BOOTNODES="enode://44ddda1b91c8d2ee73c857c384fa826e405deacc3f54559dbaab2db7b30c3fc7c67ae5c07f08ffb0886530175ee8bddd9266ed33e6fea1feef13c6a52902f549@52.197.174.25:30303,enode://5c3793042b61d346a069cf041030131751f8450a24818808bc9e861d276b39a71b138c43cf707d30c467156f5aba8294506962b0eee6dac1da1e18a8105a25fe@13.230.184.237:30303"

DATADIR=/data/testnet
GENESIS=/genesis.json
JWT=$DATADIR/jwtsecret

mkdir -p "$DATADIR"

# Shared secret for the Engine API (authrpc) between geth and lighthouse.
# Generated once here; joct-lighthouse mounts ../el/data read-only at /jwt and
# waits for the file. od/tr instead of openssl, which the geth image lacks.
if [ ! -s "$JWT" ]; then
  echo "[testnet] Generating JWT secret at $JWT..."
  head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$JWT"
  chmod 644 "$JWT"
fi

# Run on every start: initializes a fresh datadir, and on an existing one
# (e.g. synced before the merge) stores the genesis config with
# terminalTotalDifficulty. Idempotent.
echo "[testnet] Applying genesis from $GENESIS..."
geth init --datadir "$DATADIR" "$GENESIS"

exec geth \
  --datadir "$DATADIR" \
  --networkid "$NETWORKID" \
  --syncmode "${SYNCMODE:-full}" \
  --gcmode "${GCMODE:-full}" \
  --bootnodes "${BOOTNODES:-$DEFAULT_BOOTNODES}" \
  --port 30303 \
  --http \
  --http.addr 0.0.0.0 \
  --http.port 8545 \
  --http.api "${HTTP_APIS:-eth,net,web3,txpool}" \
  --http.vhosts '*' \
  --http.corsdomain '*' \
  --ws \
  --ws.addr 0.0.0.0 \
  --ws.port 8546 \
  --ws.api "${WS_APIS:-eth,net,web3}" \
  --ws.origins '*' \
  --authrpc.addr 0.0.0.0 \
  --authrpc.port 8551 \
  --authrpc.vhosts '*' \
  --authrpc.jwtsecret "$JWT" \
  "$@"
