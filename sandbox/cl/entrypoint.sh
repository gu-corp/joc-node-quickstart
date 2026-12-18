#!/bin/sh
set -e

# JOC sandbox consensus layer (Lighthouse). config.yaml, genesis.ssz and
# deposit_contract_block.txt (mounted at /) come from the sandbox1 network operator.
# PRESET_BASE is gnosis (5s slots, 16-slot epochs) — compiled into Lighthouse.

# Bootnode ENR supplied for the sandbox1 dev network — override via BOOT_ENRS in .env.
DEFAULT_BOOT_ENRS="enr:-IS4QCakrBsjaKzvjxZSQBvTjY-bBKUfRepSlxSMD0CFTIkWedXm4xEphdJDwni3E7lMC5d5-i81rLW5ua-SLNze_z4BgmlkgnY0gmlwhBK0diKJc2VjcDI1NmsxoQOMFCDvRSeGeAB9NmKQ0QZtpnbepHN5r7VWG7-iriDTA4N1ZHCCIyg"

DATADIR=/data
CONFIGDIR="$DATADIR/config"
# Written by sandbox-node into ../el/data/sandbox (mounted read-only at /jwt).
JWT=/jwt/sandbox/jwtsecret
EXECUTION_ENDPOINT=http://sandbox-node:8551

# --testnet-dir needs the three files in one directory. Refreshed on every
# start so an updated bundled config takes effect.
mkdir -p "$CONFIGDIR"
cp /config.yaml /genesis.ssz /deposit_contract_block.txt "$CONFIGDIR/"

# The execution node writes the JWT secret on its first start.
while [ ! -s "$JWT" ]; do
  echo "[sandbox] Waiting for JWT secret at $JWT..."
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
