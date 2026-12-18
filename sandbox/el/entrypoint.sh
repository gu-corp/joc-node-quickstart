#!/bin/sh
set -e

# JOC sandbox1 dev network execution layer: chainId 1337, geth network id 1456260212.
# Proof of stake after the merge (TTD 60103838): geth follows the head
# only while the beacon node (sandbox-lighthouse) drives it over the Engine API.
NETWORKID=1456260212
# Bootnode supplied for sandbox1 — override via BOOTNODES in .env
DEFAULT_BOOTNODES="enode://c0d14cd312924582a7060923e0077a90d7cfea1368e4c1742678f338d8dc32931ddeaf920be0a7b213685ffb118c0561db79bbd577c30b094b470a9e2bd5b90b@13.196.25.74:30303"

DATADIR=/data/sandbox
GENESIS=/genesis.json
JWT=$DATADIR/jwtsecret

mkdir -p "$DATADIR"

# Shared secret for the Engine API (authrpc) between geth and lighthouse.
# Generated once here; sandbox-lighthouse mounts ../el/data read-only at /jwt and
# waits for the file. od/tr instead of openssl, which the geth image lacks.
if [ ! -s "$JWT" ]; then
  echo "[sandbox] Generating JWT secret at $JWT..."
  head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$JWT"
  chmod 644 "$JWT"
fi

# Run on every start: initializes a fresh datadir, and on an existing one
# (e.g. synced before the merge) stores the genesis config with
# terminalTotalDifficulty. Idempotent.
echo "[sandbox] Applying genesis from $GENESIS..."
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
