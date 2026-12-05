# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Workflow

Do NOT commit or push automatically. Make changes in the working tree only; the user decides when to commit and push.

## What this is

Docker Compose quickstart for running Japan Open Chain (JOC) full nodes. JOC was Clique PoA and is now proof of stake (mainnet merge 2026-11-27, gnosis preset, 5s slots), so a node is Geth `v1.13.5` (EL) + Lighthouse `v7.0.1` (CL) sharing a JWT secret — the versions officially tested by JOC; Geth v1.14+ is unsupported. No build step, no tests; the "code" is compose files, shell entrypoints, genesis JSON and beacon config.

## Architecture: two self-contained folders, duplication is intentional

`joc/` (mainnet) and `joct/` (testnet) each bundle their own `docker-compose.yml`, `.env.example`, `el/` (`genesis.json`, `entrypoint.sh`) and `cl/` (`entrypoint.sh`, `config/` with `config.yaml`, `genesis.ssz`, `deposit_contract_block.txt`). Nothing is shared between them — this was a deliberate choice (over compose profiles or a shared entrypoint) so each folder can be copied to a separate server as-is and can diverge independently. **A change to one folder's compose file or entrypoint usually needs mirroring in the other** unless it is genuinely network-specific.

Per-network constants are hardcoded in each `el/entrypoint.sh` (network ID, enodes, datadir) and `cl/entrypoint.sh` (ENRs, EL service name); runtime overrides (`BOOTNODES`, `BOOT_ENRS`, `CHECKPOINT_SYNC_URL`, `HTTP_APIS`, `WS_APIS`, host ports) flow through `.env` → compose `environment:` → entrypoint defaults of the form `${VAR:-default}`.

Key facts that are easy to get wrong:

- Testnet chainId is **10081** but the Geth network ID is **361257328** (per official docs). Mainnet is 81 for both.
- Testnet host ports are offset (18545/18546/30304/15052/19000 vs mainnet 8545/8546/30303/5052/9000) so both nodes can run side by side.
- Container ports are always 8545/8546/30303 (geth), 8551 (authrpc, not published), 5052/9000 (lighthouse); only host mappings differ.
- EL data lands in `joc/el/data/mainnet/` and `joct/el/data/testnet/`, CL data in `<folder>/cl/data/`, JWT in `<folder>/jwt/` (all gitignored). The extra network-name level under `el/data/` is load-bearing — the healthcheck's `geth attach --datadir` path must match the entrypoint's `DATADIR`.
- `genesis.json` carries `terminalTotalDifficulty` (mainnet 47370500, testnet 31123684), which must match `TERMINAL_TOTAL_DIFFICULTY` in `cl/config/config.yaml`. The EL entrypoint runs `geth init` on every start so pre-merge datadirs pick it up.
- Genesis, beacon config, enodes and ENRs come from https://github.com/japan-open-chain/mainnet/tree/main/metadata and https://github.com/japan-open-chain/testnet/tree/main/metadata (client versions/flags from https://www.japanopenchain.org/en/docs/developer/connect-joc/mainnet/). Verified current as of Dec 2026. If you update them, update both the entrypoints and the "verified as of" notes in README and entrypoint comments.

## Commands

```bash
# Run a node (from joc/ or joct/)
docker compose up -d
docker compose logs -f

# Node + optional stateless explorer (lite-explorer; mainnet :8080, testnet :18080)
docker compose --profile explorer up -d

# Validate after editing compose files (run in each changed folder)
docker compose config --quiet

# Syntax-check entrypoints after editing
sh -n joc/el/entrypoint.sh joc/cl/entrypoint.sh joct/el/entrypoint.sh joct/cl/entrypoint.sh

# Check sync (mainnet 8545, testnet 18545)
curl -s -X POST -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"eth_syncing","params":[],"id":1}' \
  http://localhost:8545

# Beacon peers (mainnet 5052, testnet 15052)
curl -s http://localhost:5052/eth/v1/node/peer_count
```

There is no CI; `docker compose config` + `sh -n` is the whole verification story.
