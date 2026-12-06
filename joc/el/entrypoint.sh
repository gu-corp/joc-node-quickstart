#!/bin/sh
set -e

# JOC mainnet execution layer: chain id 81, geth network id 81.
# Proof of stake since block 27226386 (merge 2026-11-27): geth follows the head
# only while the beacon node (joc-lighthouse) drives it over the Engine API.
NETWORKID=81
# Official bootnodes from japan-open-chain/mainnet metadata/enodes.yaml (verified current as of Dec 2026) — override via BOOTNODES in .env
DEFAULT_BOOTNODES="enode://8b63e3a1e813abf8161d93927110e70dc3e67f68bc646223c2577adedc3f8851817793aed1d3295bc66cb6cb732901a3d6d6c1d19eb7a73d6eb5ed8a351d34a4@35.78.149.60:30303,enode://c4932c2dd202e7d0480860a97eba80f352d931d896d48ec43a55126806769cfcbe22666efc43f9aea510b5aa7be98eb20d9d9ec1a236309e158787356da5126a@57.182.159.64:30303"

DATADIR=/data/mainnet
GENESIS=/genesis.json
JWT=$DATADIR/jwtsecret

mkdir -p "$DATADIR"

# Shared secret for the Engine API (authrpc) between geth and lighthouse.
# Generated once here; joc-lighthouse mounts ../el/data read-only at /jwt and
# waits for the file. od/tr instead of openssl, which the geth image lacks.
if [ ! -s "$JWT" ]; then
  echo "[mainnet] Generating JWT secret at $JWT..."
  head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$JWT"
  chmod 644 "$JWT"
fi

# Run on every start: initializes a fresh datadir, and on an existing one
# (e.g. synced before the merge) stores the genesis config with
# terminalTotalDifficulty. Idempotent.
echo "[mainnet] Applying genesis from $GENESIS..."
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
