# OVH topology plan (2026-12-12)

The owner, 12-12: "Choose the plan without a Cardano node, we'll leave the Cardano node for
another time. Run the plan." So plan B, running; its status and measurements are in README.md.
Status 12-12: phase 0 done; phase 2's first run done (rehearsal destroyed); phase 1 started (the
spec, its laws and proofs; web-a/web-b's NixOS not yet); phase 3 (orders) not done.

The owner, 12-12: XPSOasis production goes on the new xty box on OVH (VPS-3, option 1).
"No DNS change or movement in how the Hetzner XPSOasis Project work. We want to
reproduce everything in OVH." A Cardano node, and what he really wants: a Midnight node.
Run everything at once, with redundancy for uptime; reuse the nvidia (cuda-release-lab)
and directo research; assess Terraform. Then: "make me an alternate plan without the
Cardano+Midnight inclusion and compare".

Prices: OVH public catalog (subsidiary WE, USD, ex tax, month to month), 2026-12-12;
20.0 MXN/USD. Stock from OVH's public availability API, the same day.

## Facts this rests on

- Midnight: a full or RPC node is permissionless. It needs a synced cardano-node, cardano-db-sync
  and its PostgreSQL (TLS only since midnight-node 2.1.101). Block production: only the federated
  operators (FNOs); SPO registration is not open on any network (D parameter gives registered SPOs
  0 seats; docs PR #1699). A Midnight block producer must first be a registered Cardano SPO.
- Cardano: one node = one server. A stake pool = block producer (private) + relays (public): 2 servers
  minimum, 3 usual (BP + 2 relays). Not needed for a Midnight full node.
- Sizes: cardano-node 11.0.1 in memory: 24 GB RAM, 300-350 GB disk (release notes; the
  cardano-stake-pool repo pins 11.0.1). Midnight docs: 32 GB+ RAM for mainnet. db-sync + PostgreSQL:
  64 GB RAM, 700 GB+ SSD, 60k IOPS (Cardano Foundation baseline). midnight-node: ~110 GiB on preprod
  (community), mainnet unknown. So one Midnight box: 64 GB minimum, 128 GB comfortable, ~2 TB NVMe.
- Hetzner XPSOasis project (read-only): xpsoasis-8gb cpx31 (prod, xpsoasis.org, 5% CPU, 37 GB/mo out),
  xesoasis-4gb cpx22 (prod), dev cx21, builder cpx42 (idle but for ~3 days a month), Storage Box BX11;
  2,246 MXN/mo. xty (Hetzner cx33 + Storage Box): 261 MXN/mo.
- olimpo has no /dev/kvm (SVM disabled in BIOS): VM rehearsals run 10-20x slower until it is on.
- OVH Public Cloud credit: $200, unused, expires 2027-01-11, Public Cloud only (not VPS/dedicated).

## Common to both plans

- Control plane stays home: olimpo (controller, signing keys, first backup copy, stage VMs),
  delfos (backup mirror). Keys never live on prod (directo, cuda-release-lab).
- Web tier, two OVH VPS-3 2027 (6c, 12 GB, 100 GB NVMe) in two datacenters:
  - web-a, BHS (Canada, closest to Mexico): primary. Every xty site + xpsoasis (Bend) + aaspectra
    + xesoasis, PostgreSQL primary.
  - web-b, GRA (France): hot standby. Same NixOS closure, PostgreSQL streaming replica, upload dirs
    copied with a freshness metric.
  - Each app runs two instances behind nginx (directo-roll): zero-downtime deploys; deploy web-b
    first, then web-a.
- mon, VPS-1 2027 in a third datacenter (UK or WAW): Prometheus, blackbox probes, Alertmanager,
  Grafana, burn-rate SLO alerts, Watchdog (cuda-release-lab L6). Monitoring outside the boxes it watches
  (today xty monitors itself). Also the witness if failover is ever automated.
- Private network: WireGuard mesh declared in NixOS (VPS can't join vRack).
- Failover: one `failover` command whose decision is Bend with laws (at most one primary; promote
  only after the old primary is fenced through the OVH API). Manual at first (runbook, RTO 10 min,
  SLO 99.9%), automatic only after drills. Traffic: Cloudflare Load Balancing health checks
  (~$5/mo, unverified) for the Cloudflare domains. xpsoasis.org (GoDaddy) needs its own choice at cutover.
- Backups (directo + 3-2-1): nightly dump pulled to olimpo restic, mirror on delfos, third copy in
  OVH S3 with object lock in another region; WAL archive to S3 for point-in-time restore. Every
  backup restores and is compared before it counts (cuda-release-lab b1).
- Topology: one topology.nix, Bend spec + laws + must-fail gates (directo R2, cuda-release-lab).
  New laws: one primary; the standby is in another datacenter; no two copies on one host; the producer
  is never public (plan A, later).
- Install: nixos-anywhere from olimpo (erases the disk; rehearsed first).
- Mail: send-only. OVH port 25 is uncertain, so plan for 587 to a relay.

## Plan A: with Midnight

Common + `chain`, one dedicated server in BHS: cardano-node (no keys) + db-sync + PostgreSQL 17 (TLS)
+ midnight-node (full/RPC), bootstrapped from Mithril. Its spare CPU also takes dev/staging and the
builder (web prod stays off it). Chain DB isn't backed up (it can re-sync, RTO ~1 day); configs and
any keys are. One chain box gives no redundancy. A second costs the same again.
Later, once Midnight opens SPO registration: + a block producer (private) + a second relay, register
the pool (500 ADA deposit + pledge; check the current parameters).

Chain box options:
| box | RAM | NVMe | USD/mo | MXN/mo | stock 12-12 |
|---|---|---|---|---|---|
| SYS-3 (Xeon-E 2288G) | 128 GB | 2x1.92 TB | 124 | 2,480 | none |
| KS-5-A (Xeon E-2274G) | 64 GB | 2x3.84 TB | 110 | 2,208 | none |
| ADVANCE-1 (EPYC 4244P) | 64 GB | 4x960 GB | 250 | 4,992 | BHS 72h |
| ADVANCE-1 (EPYC 4244P) | 128 GB | 4x960 GB | 359 | 7,180 | BHS 72h |

## Plan B: without Cardano/Midnight

Common + dev on a VPS-1 2027 (as dev cx21) + builder on demand (Public Cloud b3-16, $0.12/h,
created per build, destroyed after) instead of the idle cpx42.

## Cost (MXN/mo)

| | Plan B | Plan A |
|---|---|---|
| web-a + web-b (VPS-3) | 580 | 580 |
| mon (VPS-1) | 107 | 107 |
| dev (VPS-1) | 107 | on chain |
| builder (~30 h b3-16) | 72 | on chain |
| S3 backups (~100 GB) | 16 | 16 |
| chain | none | 2,208-7,180 |
| total | ~880 | ~2,900-7,900 |
| + Cloudflare LB (option) | +100 | +100 |
12-month commitment: VPS ~15% less. Today: 2,507 (xty 261 + Hetzner XPSOasis 2,246), kept while the
OVH copy runs dark (the owner: no change to Hetzner). After a cutover (later, with his OK) the
Hetzner bills end.

## OpenTofu (not Terraform): yes, scoped, through terranix as in directo

Manages: Public Cloud instances (rehearsal, the builder, future GPU), S3 buckets/users/policies/object
lock, Cloudflare records and the load balancer, hosts.json fed to NixOS (no hand-copied IPs; enc has
62.238.6.4 nine times), drift checks, plan-check gate in Bend, encrypted state in git.
Doesn't manage: VPS and dedicated servers. With OpenTofu those are orders: apply bills, destroy
terminates. Order them by hand (with the OK), then read or import them, never destroy (directo's xty pattern).
NixOS (enc) keeps everything inside the boxes. Reuse directo's origin/plan-terranix infra/tf/lab.nix.
Terraform itself: no (BSL license; OpenTofu is the MPL fork already used).

## Phases

0. read-only measurement (done for prices, Hetzner API; open: xty and Hetzner prod disk/RAM/DB size,
   needs the read-only SSH OK).
1. local rehearsal on olimpo: topology.nix + Bend spec + NixOS VM test (web-a, web-b, mon; failover,
   restore and alert drills). Faster with SVM on in olimpo's BIOS (owner).
2. OVH rehearsal on the $200 credit (before 2027-01-11, $0 billed): nixos-anywhere, boot mode, port 25,
   S3 object lock, latency from Mexico; plan A also syncs a mainnet Midnight stack on an hourly r3-64 to
   measure real RAM/disk before buying the chain box. Destroyed after. Needs OK.
3. order the boxes (OK).
4. dark copy: deploy through enc to the new hosts; data from olimpo dumps; no DNS (tests with
   curl --resolve); Hetzner untouched.
5. cutover per site (later; OK; DNS).
6. retire Hetzner (later; OK).

Plan ahead (nvidia): the same OpenTofu module can make hourly GPU instances (rtx5000-28 $0.60/h,
t1-45 V100 $0.77/h, l4-90 $1/h) for bendbis/CUDA work instead of vast.ai, each rental with OK, and feed
cache.hhefesto.dev the way cuda-release-lab's pipeline does.

## Midnight in detail (added 12-12, after the owner said a 3,000 MXN/mo total is viable)

- Status: mainnet since 2026-03-30 and federated (9-13 operators, among them Google Cloud, Blockdaemon,
  MoneyGram, Vodafone Pairpoint and eToro). Anyone can deploy contracts since late September 2026. SPO
  block production (Mohalu, planned for Q2-Q3 2026) is still closed: registered SPOs get 0 seats (docs
  PR #1699). Once it opens, operators are picked by delegated ADA, so a small pool would rarely be chosen.
  A full node earns nothing.
- Node kinds: full (follows the chain, serves RPC), archive (keeps every state), validator (must be a
  registered Cardano SPO). Optional: midnight-indexer (for dApps and wallets) and proof server (ZK
  proofs, on the client side).
- Official full-node stack: cardano-node 11.0.1 + cardano-db-sync 13.7.x + PostgreSQL 17 (TLS required
  since midnight-node 2.1.101) + midnight-node 2.1.101. From db-sync, Midnight reads only candidate
  registrations, the D-parameter, stake distributions, cNIGHT observations and block data.
- Sizes for the official stack: cardano-node 24-32 GB RAM, 300-350 GB. db-sync 21 GB RSS + PostgreSQL
  438 GB (May 2025, and it grows), 60k IOPS. midnight-node ~1.3 GiB RAM (preprod); an archive node is
  339 GiB on preprod, mainnet size unknown. Total: 64 GB RAM is tight and 128 GB comfortable, plus
  ~1-1.2 TB NVMe, so it needs a dedicated server.
- Light alternatives: on preprod Midnight uses 1.5 GiB of db-sync's 59.1 GiB.
  - db-sync-alt (midnight-experiments): a small PostgreSQL fed from the Blockfrost API. A mainnet
    2.1.101 archive node held the tip for 60 minutes on it. Blockfrost shuts down 2027-01-31, so it
    would need Demeter or a self-hosted Dolos.
  - mc-follower (Haskell, gRPC, midnight-node PR #2498): merge not confirmed.
  - Amaru relay: 2 GB RAM, 30-300 GB.
  None of these is in the official docs yet.
- olimpo has 16 cores, 31 GB RAM and 954 GB NVMe (309 GB free). That is too small for the official
  stack but enough to rehearse the light one.

### Within 3,000 MXN/mo
| | A3: official stack, one chain box | L: light stack, two chain VPSes |
|---|---|---|
| web tier (Plan B) | 880 | 880 |
| chain | KS-5-A 64 GB, 2x3.84 TB: 2,208 (out of stock 12-12) | 2x VPS-4 (BHS+GRA): 1,100 |
| dev on the chain box | -107 | n/a |
| total | ~2,980-3,090 | ~1,980 |
| chain redundancy | none (Mithril re-sync ~1 day) | yes |
| trust | validates Cardano itself | trusts the data provider (db-sync-alt) or unmerged code |
The chain box is an addition: the web tier doesn't change. The builder stays hourly and off the chain
box, because a build would starve the node. Choose after the $200-credit rehearsal measures mainnet
sizes for both stacks.

### A Cardano node in Bend: assessment
It would not lower the cost. The cost comes from the data kept (ledger in RAM, full history in
PostgreSQL), not from the language. Amaru (Rust) already runs a mainnet relay in 2 GB and produces
mainnet blocks, and mc-follower and db-sync-alt already cut Midnight's Cardano side to ~1.5 GiB.
A full node means: Praos consensus, the network mini-protocols, ledger rules for every era from Byron
to Conway (Dijkstra next), Plutus V1-V3 with exact costs, and Ed25519, VRF, KES, Blake2b, BLS12-381 and
secp256k1. bend-libs has none of these, no CBOR and no TCP. One ledger difference would fork us off the
chain. The only piece that would save money is a Bend Midnight follower (the mc-follower job). It needs
CBOR, Blake2b, Ed25519/VRF/KES header checks, chain-sync and Mithril verification, would take months,
and would be the third implementation.
