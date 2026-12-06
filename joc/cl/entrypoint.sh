#!/bin/sh
set -e

# JOC mainnet consensus layer (Lighthouse). config.yaml, genesis.ssz and
# deposit_contract_block.txt (mounted at /) come from japan-open-chain/mainnet metadata/.
# PRESET_BASE is gnosis (5s slots, 16-slot epochs) — compiled into Lighthouse.

# Official ENRs from japan-open-chain/mainnet metadata/bootstrap_nodes.yaml (verified current as of Dec 2026) — override via BOOT_ENRS in .env.
# First two: discovery-only bootnodes (udp 9000). Last two: beacon nodes that accept tcp/udp 9000 peers.
DEFAULT_BOOT_ENRS="enr:-IS4QN-5xInZgf5W53byTYQkpC47akSmcH70sWQYaBBgN9jLYHltJn-Z8caz3TtWYJr6v-VukAhZhcFXsSXd_44lK_UBgmlkgnY0gmlwhA2fxHCJc2VjcDI1NmsxoQI7VuK6h3X_UseemLI1VZeEEl87wgyf9aUWGDCCZ-iYK4N1ZHCCIyg,enr:-IS4QNKxaOT2oU1EiC4xl9dUsL8vay6QLx4mDEDACL22KiANAONQGXqrL1NHc07p0mKCVXsmiW6MOrerf8K2ImXcCR4BgmlkgnY0gmlwhDTG94yJc2VjcDI1NmsxoQNTBO3BsNPC9u_Z6gOg6ppZRl9EQ1UDnhkZnVm5QSazBYN1ZHCCIyg,enr:-N24QIM19z4rg1ROGeiZnJrBD2GrhgsZ64MFC7IqDGpvneHjB89YJ03PxnVB_9eB1YYjRZi0tn7Ht6JZYXES7kpkU-wPh2F0dG5ldHOIAAAAwAAAAACGY2xpZW500YpMaWdodGhvdXNlhTcuMC4xhGV0aDKQT9zM3gIAAFH__________4JpZIJ2NIJpcIQjTpU8hHF1aWOCIymJc2VjcDI1NmsxoQNmbX04etPMIiuBJqFEwCuQdWuEzhQR_cyhJng4eKdSNYhzeW5jbmV0cwCDdGNwgiMog3VkcIIjKA,enr:-N24QJaefTiHVXEOUaNkkU7YtPJGDvtx9QmPuNmiV5Sv4z3tEHw3hdMia_K3WUMk2S1t5qgN93VBl4H07r3n2M92fiEMh2F0dG5ldHOIAAAAGAAAAACGY2xpZW500YpMaWdodGhvdXNlhTcuMC4xhGV0aDKQT9zM3gIAAFH__________4JpZIJ2NIJpcIQ5tp9AhHF1aWOCIymJc2VjcDI1NmsxoQLu8KT8LXHOfLCE42OSzR2X8-6Xx3kN1ehlkar-hJmv5IhzeW5jbmV0cwCDdGNwgiMog3VkcIIjKA"

DATADIR=/data
CONFIGDIR="$DATADIR/config"
# Written by joc-node into ../el/data/mainnet (mounted read-only at /jwt).
JWT=/jwt/mainnet/jwtsecret
EXECUTION_ENDPOINT=http://joc-node:8551

# --testnet-dir needs the three files in one directory. Refreshed on every
# start so an updated bundled config takes effect.
mkdir -p "$CONFIGDIR"
cp /config.yaml /genesis.ssz /deposit_contract_block.txt "$CONFIGDIR/"

# The execution node writes the JWT secret on its first start.
while [ ! -s "$JWT" ]; do
  echo "[mainnet] Waiting for JWT secret at $JWT..."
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
