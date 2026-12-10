# Introduction

nixos-holochain runs a Holochain conductor, its hApps and the monitoring around them from a NixOS flake you write yourself.
It is for anyone who runs Holochain on NixOS, or wants to: one always-on node at home, a fleet for a team or a workshop, a community node serving a hApp's DHT.

## The gap it fills

Holochain has two deployment stories.
Holonix gives developers a Nix environment, and it is mature.
HolOS gives production edgenodes an appliance image, which you flash and run but do not author.
Nothing in between lets you describe a node declaratively and deploy it to commodity hardware.

These modules are that middle path.
One `nixos-rebuild` brings up a conductor with its keystore, installs your hApps at boot, and, if you ask for it, exports the conductor's own network metrics to a Prometheus and Grafana stack that ships with provisioned dashboards.

![The Holochain Fleet dashboard, taken from the observability VM](images/holochain-fleet-dashboard-2026-08-28.png)

## What is in the repository

- **NixOS modules in three layers.**
  `holochain-edgenode` is the core: conductor, in-process lair keystore, an idempotent hApp installer and optional metrics, on the 0.7 and 0.6 Holochain lines from one option set.
  `holochain-http-gateway` serves chosen zome functions over HTTP, `holochain-bootstrap` runs your own bootstrap and relay server, and `holochain-windtunnel` lends a machine to the Holochain Foundation's test cluster, off by default.
  `holochain-moss-node` runs Moss groups' always-online nodes, several per machine.
  `holochain-grafana`, `admin-plane` and `remote-access` serve a fleet: dashboards, a Headscale server, and the Tailscale client.
  Every option lives under `services.holochain.<part>`.

- **Two flake templates.**
  `nix flake init -t github:Sensorica/nixos-holochain/v0.1.0-rc.1#minimal` writes one edgenode, and `#fleet` writes five nodes with Grafana, a Colmena hive and a live ISO.

- **A worked example.**
  `examples/community-node` is a flake of two nodes that share one hApp on one network seed, with Grafana on the first.
  It is also the system the Holoport install test installs and boots.

- **NixOS VM tests for every module**, built in CI, so a claim in these pages about what a module does has a test behind it.

## Where it stands

v0.1.0 is the first community release.
The modules work and are VM-tested on Holochain 0.7.2 and 0.6.
The project is licensed [MIT](https://github.com/Sensorica/nixos-holochain/blob/main/LICENSE) and succeeds the archived [holoports-workshop](https://github.com/Sensorica/holoports-workshop).

## Three ways through this book

**You want a node running.**
Start with [Getting started](getting-started.md), which takes a fresh NixOS machine to a running conductor with the `#minimal` template.
Then read the [Deployment guide](deployment.md) for fleets, a live ISO and installing on a Holoport.

**You run NixOS and want the modules on your own machines.**
Read the [Architecture](architecture.md) for how the repository is laid out and why, and keep the [Module options](module-options.md) reference open.
[Starting from a template](templates/minimal.md) gets a first node evaluating, [hApp bundles](happs.md) covers where `.happ` files come from, and [Moss always-online node](moss-node.md) runs a Moss group's headless node.

**You want to change the code.**
[Contributing](contributing.md) sets the rules: open an issue first, every new module ships a VM test, and the option reference is regenerated in the same commit as any option change.
[Releasing](releasing.md) is how a version is tagged, and the [architecture decision records](adr/README.md) are the design decisions behind the code.

## Building this book

The book's sources are the Markdown files under `docs/`, with `docs/SUMMARY.md` as the table of contents.
From the repository root:

```bash
nix develop -c mdbook serve --open
```

Without the dev shell, `nix shell nixpkgs#mdbook -c mdbook build` writes the site to `book/`.
