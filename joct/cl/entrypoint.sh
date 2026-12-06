#!/bin/sh
set -e

# JOC testnet consensus layer (Lighthouse). config.yaml, genesis.ssz and
# deposit_contract_block.txt (mounted at /) come from japan-open-chain/testnet metadata/.
# PRESET_BASE is gnosis (5s slots, 16-slot epochs) — compiled into Lighthouse.

# Official ENRs from japan-open-chain/testnet metadata/bootstrap_nodes.yaml (verified current as of Dec 2026) — override via BOOT_ENRS in .env.
# Both are discovery-only bootnodes (udp 9000, no eth2 entry); no peerable beacon nodes are published for testnet yet.
DEFAULT_BOOT_ENRS="enr:-IS4QFxI50_TQU3X3oIZ5vMa9G8tp3qPemaPUL0cMqxPm3-BTylgfWrEAwYnGjNHcr63uso_62C9irOHiIQSV7DR9Z8BgmlkgnY0gmlwhA2fzpWJc2VjcDI1NmsxoQJKjjWnapOHhe1_xJSuKJqNbMuOaTsN3qAzRyrej4EJoYN1ZHCCIyg,enr:-IS4QKJrWwET3O77YV7VfmshrQdH0At5aYNNMmciaxYzHoKiOmIFrXitYiTnMIML8cc95g7Ntv0d9k-7zJB6M5MVEXABgmlkgnY0gmlwhA3ACh2Jc2VjcDI1NmsxoQIrX5QEEZzqJqsTx3MQcXwQ3TagR0FYVdXzl5731BcRgIN1ZHCCIyg"

DATADIR=/data
CONFIGDIR="$DATADIR/config"
# Written by joct-node into ../el/data/testnet (mounted read-only at /jwt).
JWT=/jwt/testnet/jwtsecret
EXECUTION_ENDPOINT=http://joct-node:8551

# --testnet-dir needs the three files in one directory. Refreshed on every
# start so an updated bundled config takes effect.
mkdir -p "$CONFIGDIR"
cp /config.yaml /genesis.ssz /deposit_contract_block.txt "$CONFIGDIR/"

# The execution node writes the JWT secret on its first start.
while [ ! -s "$JWT" ]; do
  echo "[testnet] Waiting for JWT secret at $JWT..."
  sleep 2
done

# No public checkpoint-sync endpoint is published for JOC, so default to
# syncing from genesis. Set CHECKPOINT_SYNC_URL to a trusted beacon API to skip it.
if [ -n "$CHECKPOINT_SYNC_URL" ]; then
  set -- --checkpoint-sync-url "$CHECKPOINT_SYNC_URL" "$@"
else
  set -- --allow-insecure-genesis-sync "$@"
fi

exec lighthouse beacon_node \
  --datadir "$DATADIR" \
  --testnet-dir "$CONFIGDIR" \
  --boot-nodes "${BOOT_ENRS:-$DEFAULT_BOOT_ENRS}" \
  --execution-endpoint "$EXECUTION_ENDPOINT" \
  --execution-jwt "$JWT" \
  --port 9000 \
  --disable-quic \
  --http \
  --http-address 0.0.0.0 \
  --http-port 5052 \
  "$@"
