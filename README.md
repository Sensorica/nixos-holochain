# nixos-holochain

NixOS modules for running Holochain on your own machines.
You describe a node in Nix, and the modules produce the conductor, its keystore, the hApps you named installed at boot, metrics, a Grafana dashboard and an HTTP gateway.
One `nixos-rebuild` brings it up, and every change is a NixOS generation you can roll back.

This is for anyone who runs Holochain nodes on NixOS, or wants to: one always-on node at home, a fleet for a team or a workshop, a community node serving a hApp's DHT.
It sits between Holonix, which gives developers a Nix environment, and HolOS, an appliance image you flash and run but do not author.

**Release:** v0.1.0 is the first community release, and its first candidate is `v0.1.0-rc.1`.
Every example below pins it.
See the [CHANGELOG](CHANGELOG.md).
**License:** [MIT](LICENSE), the license of nixpkgs, so any module here can be reused in other flakes or proposed upstream.
The hApps these modules run keep their own licenses.
**Documentation:** the book at [sensorica.github.io/nixos-holochain](https://sensorica.github.io/nixos-holochain/), built from `docs/` with mdBook.

---

## Quick start

On a machine already running NixOS with flakes enabled:

```bash
nix flake init -t github:Sensorica/nixos-holochain/v0.1.0-rc.1#minimal
```

That writes a flake with one `nixosConfigurations.edgenode`, a `configuration.nix` to edit, and a placeholder `hardware-configuration.nix` to replace with `nixos-generate-config --show-hardware-config` from the target machine.
The templates at this tag were written for NixOS 26.05: on a machine installed with 26.11, set `nixpkgs.url` to `github:NixOS/nixpkgs/nixos-26.11` and `system.stateVersion` to `"26.11"`.
A fleet built from this tag on 26.11 has Grafana download its Prometheus data source at start, so its dashboards stay empty without internet; `main` installs it from the Nix store.
Set the template's `nixos-holochain.url` to `github:Sensorica/nixos-holochain/v0.1.0-rc.1` too, so the node builds from the tag, then:

```bash
nix flake check --no-build
sudo nixos-rebuild switch --flake .#edgenode
```

The first switch compiles Holochain from source unless it is given the Holochain Foundation's binary cache.
[Getting started](docs/getting-started.md) goes from a fresh NixOS install to a running conductor, step by step, and has the command that passes the cache.

A fleet of five, with Grafana on the first node, a Colmena hive and a live ISO:

```bash
nix flake init -t github:Sensorica/nixos-holochain/v0.1.0-rc.1#fleet
```

### Adding the modules to a flake you already have

Take the input and import the module.
The module brings its packages with it, so your flake needs no holonix input and no `specialArgs`.

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixos-holochain.url = "github:Sensorica/nixos-holochain/v0.1.0-rc.1";
  };

  outputs = {nixpkgs, nixos-holochain, ...}: {
    nixosConfigurations.my-node = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        nixos-holochain.nixosModules.holochain-edgenode
        {
          services.holochain.edgenode = {
            enable = true;
            openFirewall = true;
            happs.my-app = {
              src = ./my-app.happ;
              networkSeed = "my-network-2026";
            };
          };
        }
      ];
    };
  };
}
```

Pin the tag, and your `flake.lock` holds the exact revision it resolved.
`nix flake update nixos-holochain` moves it to a newer release.

### Trying it in a VM

No hardware needed:

```bash
nixos-rebuild build-vm --flake github:Sensorica/nixos-holochain/v0.1.0-rc.1#minimal-vm
./result/bin/run-*-vm

# or the observability stack, with Grafana forwarded to http://localhost:13000
nixos-rebuild build-vm --flake github:Sensorica/nixos-holochain/v0.1.0-rc.1#observability-vm
./result/bin/run-observability-vm-vm
```

---

## Holochain lines

A line is a version of Holochain, with the packages that go with it.
You pick one by name with `line`, and the modules take the conductor, `hc` and the HTTP gateway from it.

| `line` | Holochain | HTTP gateway | Notes |
|---|---|---|---|
| `"0.7"` | 0.7.x, from holonix `main-0.7` | `hc-http-gw` 0.4.2 | The default. |
| `"0.6"` | 0.6.3, from holonix `main-0.6` | `hc-http-gw` 0.3.5 | |
| `"moss-0.15"` | 0.6.1, with Moss 0.15 | | For Moss nodes. |
| `"moss-0.16"` | 0.7.1 with mDNS, with Moss 0.16 | | For Moss nodes. |

```nix
services.holochain.edgenode.line = "0.6";
```

When `package` is set and `line` is not, `line` follows that package.
A package from another line than `line` is refused when the configuration is evaluated, so a mismatch never reaches the machine.
On the 0.6 line, check a node with `hc sandbox call --running 4444 list-apps` instead of `hc client call --port 4444 list-apps`.
[Architecture](docs/architecture.md#lines-holochain-and-moss-versions-by-name) explains what differs between the lines.

---

## Modules

| Module | What it does |
|--------|--------------|
| `holochain-edgenode` | Conductor with an in-process lair keystore, an idempotent hApp installer, and optional Prometheus metrics. Runs the 0.7 and 0.6 lines from one option set. |
| `holochain-grafana` | Prometheus and Grafana on the monitor node, with recording rules for every state and five provisioned dashboards, each titled with its reader's question. Needs `adminPasswordFile`: no option takes a password in clear. |
| `holochain-http-gateway` | `hc-http-gw` in front of the conductor, exposing named zome functions over HTTP. Nothing is exposed by default. |
| `holochain-bootstrap` | The Kitsune2 bootstrap and relay server on your own machine, so a fleet finds itself without the Foundation's test server. See [Running your own bootstrap and relay](docs/deployment.md#running-your-own-bootstrap-and-relay). |
| `holochain-windtunnel` | Opt-in, off by default: joins the machine to the Holochain Foundation's Nomad cluster to run their Wind Tunnel scenarios. |
| `holochain-moss-node` | Moss groups' always-online nodes as services, beside the edgenode: `services.holochain.moss.nodes.<name>`, one per group, several per machine, each on its own Moss line. Not part of `nixosModules.default`, because each node runs a conductor of its own. See [`docs/moss-node.md`](docs/moss-node.md). |
| `admin-plane` | Headscale behind nginx with ACME, and optionally Grafana on a public name. Not part of `default`: one machine per fleet runs it. See [`docs/admin-plane.md`](docs/admin-plane.md). |
| `remote-access` | The Tailscale client, logged into your Headscale. It needs `loginServer`. |

Every option lives under one namespace, `services.holochain.<part>`: `edgenode`, `gateway`, `bootstrap`, `windtunnel`, `services`, `moss`, and the fleet's `fleet.grafana`, `fleet.adminPlane` and `fleet.remoteAccess`.
The module names stay as they are.
The paths used before v0.1.0, such as `services.holochain-edgenode`, `services.holochain-grafana` and `services.admin-plane`, still evaluate as aliases that warn with the new path, until the release after v0.1.0.
The [CHANGELOG](CHANGELOG.md) lists every rename.

Key options for `services.holochain.edgenode`:

| Option | Default | Description |
|--------|---------|-------------|
| `enable` | `false` | Enable the edgenode |
| `line` | `"0.7"` | The Holochain line; follows `package` when only that is set |
| `package` | the line's `holochain` | Holochain conductor binary |
| `hcPackage` | the line's `hc` | Holochain CLI used by the hApp installer |
| `dataDir` | `/var/lib/holochain` | Persistent state directory |
| `adminPort` | `4444` | Admin WebSocket port |
| `appPort` | `8888` | App WebSocket port |
| `happs` | `{}` | hApps to install at first boot |
| `nodeExporter.enable` | `false` | node_exporter for host metrics |
| `conductorMetrics.enable` | `false` | The conductor's own `holochain_*` series |
| `openFirewall` | `false` | Open firewall ports |

The full reference is [`docs/module-options.md`](docs/module-options.md), generated from the declarations by `nix build .#options-doc`.

---

## Documentation

| Where | What |
|---|---|
| [`docs/getting-started.md`](docs/getting-started.md) | A fresh NixOS machine to a running conductor with the `#minimal` template |
| [`docs/deployment.md`](docs/deployment.md) | Single node, Colmena fleet, live ISO, installing on a Holoport, rescuing a failed install, verification, rollback |
| [`docs/architecture.md`](docs/architecture.md) | How the repository is laid out, the decisions behind it, and how one module serves several Holochain lines |
| [`docs/observability.md`](docs/observability.md) | The metrics, the states, the dashboards and the services list |
| [`docs/module-options.md`](docs/module-options.md) | Every option, generated from the declarations |
| [`templates/minimal/README.md`](templates/minimal/README.md), [`templates/fleet/README.md`](templates/fleet/README.md) | What each template contains and how to deploy it |
| [`examples/community-node/README.md`](examples/community-node/README.md) | Two community nodes on one network seed, Grafana on the first |
| [`happs/README.md`](happs/README.md) | Referencing a hApp bundle by hash |
| [`docs/adr/README.md`](docs/adr/README.md) | The architecture decision records |

---

## Tests

Every module ships a NixOS VM test, built in CI, so a claim in the documentation about what a module does has a test behind it.
Checks live one per file under [`tests/`](tests/), and [`nix/checks.nix`](nix/checks.nix) lists them.

| Check | What it proves |
|---|---|
| `vmTest`, `vmTest-0_6` | A bare conductor comes up and answers `list-apps` on each line |
| `vmTestWithHapp`, `vmTestWithHapp-0_6` | A hApp installs once, stays enabled, and survives a cold boot, with its `holochain_dht_*` series on `/metrics` |
| `vmTestConductorMetrics-0_6`, `vmTestConductorMetrics-0_7` | The conductor's gauges appear on `/metrics` on each line |
| `vmTestGrafana` | The dashboards are provisioned, and every panel query answers through Grafana's own query API |
| `vmTestServices` | The node page names exactly the services the enabled modules installed, and a failed one reads as such |
| `vmTestGateway` | A zome read answers 200 with JSON through the gateway, and a function outside the allow list answers 403 |
| `vmTestBootstrap` | Two 0.6 edgenodes with no internet find each other through a `holochain-bootstrap` server |
| `vmTestBootstrap-0_7`, `vmTestBootstrap-0_7-server-0_7_1` | The same on Holochain 0.7.2, through the server holonix builds and through the stock 0.7.1 `kitsune2-bootstrap-srv`, with the relay URL without a `/relay` path; the falsifier `vmTestBootstrap-0_7-relayPrefix`, with the path, must fail |
| `edgenodeRelayWarning` | A relay URL ending in `/relay` warns on Holochain 0.7.2 and later, and is silent on the root form, on 0.7.1, on 0.6 and with the default relay |
| `vmTestAdminPlane` | A client joins the tailnet through nginx, and Grafana answers on its own name |
| `vmTestMossNodes`, `vmTestMossMigration` | Two Moss nodes share one machine, and a single node migrates to an instance and stays in its group |
| `vmTestHoloportInstall` | `holoport-install` lays out an empty disk and installs `node-01` of `examples/community-node`, which then boots under SeaBIOS |
| `publicGuard`, `layout` | Nothing names an organisation's own network, and every exported module sits in one of the three layers |
| `lines`, `optionAliases` | A package from another line is refused, and every pre-v0.1.0 option path still evaluates |

```bash
nix flake check --no-build --all-systems
nix build .#checks.x86_64-linux.vmTestGateway -L
```

---

## Used by

Running nixos-holochain somewhere?
Open a pull request adding your deployment to this list.

---

## Repository structure

```
nixos-holochain/
├── flake.nix                          # inputs, and the parts under nix/
├── nix/                               # one flake-parts file per family of outputs: modules, lines, templates, packages, checks, docs
├── modules/
│   ├── holochain/                     # the node layer: what one machine runs
│   ├── moss/                          # Moss always-online nodes
│   └── fleet/                         # Grafana, the admin plane, remote access
├── observability/                     # the exporter, jq programs, rules, dashboards and their tests
├── packages/                          # hc-http-gw per line, the bootstrap server, Moss wdocker
├── templates/
│   ├── minimal/                       # nix flake init -t …#minimal: one edgenode
│   └── fleet/                         # nix flake init -t …#fleet: five nodes, Grafana, live ISO
├── examples/
│   └── community-node/                # two community nodes, in a flake of their own
├── tests/                             # one file per check, VM tests included, with their fixtures
├── happs/                             # .happ bundles (not committed, see happs/README.md)
├── secrets/                           # private material only, gitignored except *.example
├── scripts/                           # holoport-install.sh, changelog-section.sh
├── CHANGELOG.md                       # one section per release, published as its release note
├── book.toml                          # the documentation book, built from docs/ with mdBook
└── docs/                              # the book's pages, the ADRs and the generated option reference
```

---

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md).
In short: open an issue first, format with alejandra, every new module ships a VM test, and regenerate `docs/module-options.md` in the same commit as any option change.
[`docs/releasing.md`](docs/releasing.md) is how a maintainer cuts a release.

---

## Roadmap

**Done in v0.1.0**
- [x] Modules for the edgenode, Grafana, the HTTP gateway, a bootstrap and relay server, the Wind Tunnel runner, Moss nodes, the admin plane and remote access, VM-tested on Holochain 0.6.3 and 0.7
- [x] One option namespace, `services.holochain.<part>`, with aliases for the old paths for one release
- [x] A line registry: pick a Holochain or Moss line by name
- [x] Several Moss nodes on one machine
- [x] Templates (`#minimal`, `#fleet`) and a neutral example, `examples/community-node`
- [x] The option reference generated from the declarations, with a CI drift check
- [x] A publication guard, so the repository stays free of anyone's own network
- [x] The documentation book at [sensorica.github.io/nixos-holochain](https://sensorica.github.io/nixos-holochain/)

**Later**
- [ ] hREA module, composable with the edgenode module
- [ ] sops-nix or agenix integration for secrets
- [ ] Lair keystore as a separate service with its own lifecycle
- [ ] Backup and restore procedures
- [ ] Conductor version upgrade paths

---

## Acknowledgements

Built at [Sensorica](https://sensorica.co), Montreal's open value network.
