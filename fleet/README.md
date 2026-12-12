# fleet

(enc/fleet: was `~/src/hosting`, moved into enc with its history on
2026-12-12. Run its commands from here: `nix run ./fleet#tf -- ...`, or
`nix run .#...` inside `fleet/`.)

Plan B of PLAN.md (the owner, 2026-12-12: "Choose the plan without a Cardano
node, we'll leave the Cardano node for another time. Run the plan."): every
xty site, XPSOasis (Bend), aaspectra and xesoasis on two OVH VPS-3 (web-a in
BHS, primary; web-b in GRA, hot standby), monitoring on a VPS-1 elsewhere,
dev on a VPS-1, the builder hourly. The Hetzner XPSOasis project is not
touched (read-only); xty keeps running until a cutover the owner approves.

| piece | what it is |
|---|---|
| `topology.nix` | the one source of truth: hosts, kinds, datacenters, roles, backup copies |
| `spec/` | what the topology and the failover mean, in Bend 2: `Model.bend`, `LAWS.bend`, `PROOF.bend`; `Check.bend` checks topology.nix's facts (`facts.nix` writes `Facts.bend`); `FALSE.bend` is a law that must fail |
| `tf/rehearsal.nix` | OpenTofu (terranix): the rehearsal's Public Cloud boxes and a versioned, object-locked bucket |
| `hosts/` | NixOS for the rehearsal boxes (disko: BIOS and UEFI both) |
| `bin/ovh.zsh` | one signed OVH API call with mugen's key (never printed) |
| `bin/drill.zsh` | the failover drill: fence through the API, promote only once SHUTOFF |

```sh
nix flake check                         # the laws, the facts, and that both gates can fail
nix run .#tf -- rehearsal plan          # then: apply / destroy (state encrypted, secrets/tofu-passphrase.age)
nix run .#install -- rh-gra <ip>        # nixos-anywhere; erases that box, refuses any non-rehearsal host
bin/drill.zsh <primary-ip> <primary-instance-id> <standby-ip>
```

## Phase 0, measured 2026-12-12 (read-only)

- XPSOasis prod (xpsoasis-8gb, 65.109.162.220, Hetzner cpx31): NixOS 26.05,
  4 cores (EPYC-Rome), 7.7 GB RAM with 0.8 GB used, 15 of 153 GB disk,
  PostgreSQL 18.7 with xpsoasis_db at 80 MB (file_post 54 MB of it),
  /var/lib/postgresql 515 MB, the backend 141 MB (peak 327 MB). Serves
  xpsoasis.org, www and xpsoasis.net through nginx to :3003;
  cattleServer watches the sites. Load average 0.00.
- xty (62.238.6.4, Hetzner cx33): 4 cores, 7.7 GB RAM with 1.6 GB used, no
  swap, 40 of 75 GB disk; PostgreSQL 16.16, largest database expedientes
  391 MB; /var/lib/private 3.1 GB; Grafana 442 MB and PostgreSQL 894 MB the
  largest services.
- So one VPS-3 (12 GB, 100 GB) holds both with room.

## Phase 2, the first rehearsal run, 2026-12-12 (Public Cloud, the $200 credit)

Two d2-4 boxes (2 vCPU, 4 GB, $0.0244/h each) for about an hour and an empty
bucket, all destroyed after (`tf rehearsal destroy`: 3 destroyed; the API
lists no instance and no bucket).

| question | answer |
|---|---|
| nixos-anywhere on OVH | yes: Debian 12 image, kexec, disko, NixOS 26.11 running, 154-176 s per box |
| boot mode | BIOS (SeaBIOS); disk `/dev/sda` (QEMU HARDDISK) |
| network | IPv4 by DHCP (/32) works; the IPv6 the image had (static /128 from cloud-init) is lost: NixOS must set it from the host's facts |
| latency from olimpo (Mexico) | BHS 72 ms, GRA/RBX/SBG 150 ms, xty 194 ms, XPSOasis prod 197 ms |
| WireGuard between boxes | works, 235 Mbit/s over it (d2-4), 1 ms inside GRA11 |
| PostgreSQL 17 streaming over WireGuard | works (pg_basebackup -R, replay lag ~1 ms) |
| fenced failover | 10.6 s to SHUTOFF through the API, promoted at 14.6 s, writable at 16.5 s; 2003 of 2003 committed rows kept |
| old primary after a reboot | PostgreSQL stays down: no second primary (needs both `postgresql.service` and `postgresql.target` out of multi-user, see hosts/rehearsal.nix) |
| outbound mail | 25, 465 and 587 all closed from a new project's boxes; 443 open |
| bucket | versioning and object lock (governance, P1D) on, read back through the API |

Not answered yet, by OVH's limits on a new project:

- BHS5: instance quota 0 (409 "instance quota 0 reached"); only GRA11 has
  quota (3 instances, 6 cores, 25 GB).
- Project users, so S3 keys: `POST /cloud/project/{id}/user` answers 403
  "You are not allowed". The erase-refusal test of the locked bucket waits.

One failure, in the rehearsal only: the first drill ran before `bin/ovh.zsh`
worked (it set zsh's `path`, which is `$PATH`), so the stop was never sent,
and the hand-typed steps promoted the standby anyway: both boxes were
primary until the old one was stopped by hand. That is why `bin/drill.zsh`
refuses to promote unless the API says SHUTOFF, and why the failover
command must be the spec's `Duo.failover`, not a list of steps.
