# joc-node-quickstart

Spin up a [Japan Open Chain](https://www.japanopenchain.org/en/docs/developer/connect-joc/mainnet/) full node with Docker Compose. One folder per network — run either, or both side by side:

| Network | Folder | Token | Chain ID | Geth network ID | Explorer |
|---|---|---|---|---|---|
| mainnet | `joc/` | JOC | 81 | 81 | https://explorer.japanopenchain.org |
| testnet | `joct/` | JOCT | 10081 | 361257328 | https://explorer.testnet.japanopenchain.org |

Both networks were Clique PoA and are now proof of stake (5s blocks): mainnet merged on 2026-11-27 (last PoA block `27226385`, first PoS block `27226386`). A node is therefore two containers — Geth `v1.13.5` (execution layer) and Lighthouse `v7.0.1` (consensus layer), the versions officially tested by JOC, sharing a JWT secret over the Engine API. Override with `GETH_VERSION` / `LIGHTHOUSE_VERSION` in `.env`; Geth v1.14+ is not supported by JOC. Each folder is fully self-contained: compose files, genesis, beacon config, entrypoints, and `.env` all live inside it.

## Quick start

```bash
# Mainnet
cd joc && docker compose up -d

# Testnet
cd joct && docker compose up -d

# Follow logs (from the network's folder)
docker compose logs -f
```

Both can run at the same time — host ports don't overlap (see below). No `.env` needed for defaults — official genesis, beacon config and bootnodes are bundled. Copy `.env.example` to `.env` inside a network folder to remap ports or override bootnodes for that network.

On every start the execution entrypoint runs `geth init` from the bundled genesis (idempotent; it also writes `terminalTotalDifficulty` into a datadir synced before the merge) and generates the JWT secret once inside the execution datadir (`joc/el/data/mainnet/jwtsecret`, `joct/el/data/testnet/jwtsecret`); `<net>-lighthouse` waits for Geth to be healthy, reads that file through a read-only mount of `el/data`, then syncs from genesis. Without the beacon node Geth stops following the head after the merge block. `Looking for peers` in the logs means no bootnode connection yet. Chain data lands in `<folder>/el/data/` and `<folder>/cl/data/` (gitignored).

The beacon chain syncs from genesis with `--allow-insecure-genesis-sync` because JOC publishes no checkpoint-sync endpoint. If you have a trusted beacon API, set `CHECKPOINT_SYNC_URL` in `.env` instead.

## Check sync status

```bash
# Current block (mainnet: 8545, testnet: 18545)
curl -s -X POST -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' \
  http://localhost:8545

# Syncing state (false = fully synced)
curl -s -X POST -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"eth_syncing","params":[],"id":1}' \
  http://localhost:8545

# Beacon node peers (mainnet: 5052, testnet: 15052)
curl -s http://localhost:5052/eth/v1/node/peer_count
curl -s http://localhost:5052/eth/v1/node/syncing
```

## Endpoints

| Endpoint | Mainnet (`joc/`) | Testnet (`joct/`) |
|---|---|---|
| HTTP JSON-RPC | 8545 | 18545 |
| WebSocket | 8546 | 18546 |
| P2P (TCP/UDP) | 30303 | 30304 |
| Beacon HTTP API | 5052 | 15052 |
| Beacon P2P (TCP/UDP) | 9000 | 19000 |
| Explorer (optional) | 8080 | 18080 |

Override host ports in each folder's `.env`. The Engine API (8551) is reachable only between the two containers and is not published.

## Optional block explorer

Each folder ships an opt-in [ethereum-lite-explorer](https://github.com/Alethio/ethereum-lite-explorer) service — stateless, no database, the browser talks straight to the node's RPC:

```bash
docker compose --profile explorer up -d   # node + explorer
docker compose --profile explorer down    # stop both
```

Then open http://localhost:8080 (mainnet) or http://localhost:18080 (testnet). It browses blocks/txs/accounts live from the node; there is no indexer, so per-address transaction history is not available. `EXPLORER_NODE_URL` must be the RPC URL as seen from your browser (default `http://localhost:8545`) — change it in `.env` if the node runs on a remote host.

## Layout

```
joc/docker-compose.yml         # mainnet: geth + lighthouse (+ optional explorer)
joc/el/genesis.json            # execution genesis (japan-open-chain/mainnet metadata/)
joc/el/entrypoint.sh           # JWT + geth init on every start, then full sync
joc/cl/config.yaml             # beacon config (japan-open-chain/mainnet metadata/)
joc/cl/genesis.ssz             # beacon genesis state
joc/cl/deposit_contract_block.txt
joc/cl/entrypoint.sh           # lighthouse beacon_node (joc-lighthouse)
joc/.env.example
joct/...                       # testnet, same layout as joc/
<folder>/el/data/, cl/data/    # chain data per layer (gitignored); JWT secret lives in el/data/<network>/
```

## Notes

- RPC binds `0.0.0.0` inside the container with CORS `*` — fine for local dev; on a public server, do not expose the RPC/WS ports directly (use a firewall or an authenticated reverse proxy).
- Mainnet has been producing 5s blocks since 2022 — a full sync from genesis takes a while and needs a few hundred GB on SSD. Testnet is lighter.
- Genesis, beacon config and bootnodes come from [japan-open-chain/mainnet](https://github.com/japan-open-chain/mainnet/tree/main/metadata) and [japan-open-chain/testnet](https://github.com/japan-open-chain/testnet/tree/main/metadata) `metadata/` (verified current as of Dec 2026). If the node can't find peers, check `enodes.yaml` / `bootstrap_nodes.yaml` there and set `BOOTNODES` / `BOOT_ENRS` in the folder's `.env`.
- Testnet publishes only discovery-only consensus bootnodes (no `eth2` entry). Mainnet also lists two beacon nodes that accept peers directly. If the testnet beacon node stays at 0 peers, add a reachable testnet beacon ENR to `BOOT_ENRS`.
- The beacon node runs with `--disable-quic`. Inbound beacon peers dial the host port, but the ENR advertises container port 9000, so on testnet (host 19000) the node is effectively outbound-only. That is fine for following the chain.
- Migrating from the pre-merge layout: move `joc/data/mainnet` to `joc/el/data/mainnet` and `joct/data/testnet` to `joct/el/data/testnet` to keep synced chain data (older single-folder layout: `data/mainnet`, `data/testnet`).
