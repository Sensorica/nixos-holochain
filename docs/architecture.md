# Architecture

This page explains how the repository is put together and why.
Read it before you change a module, write a flake that imports several of them, or add a Holochain line.
If you only want a node running, start with [Getting started](getting-started.md) and come back later.

## The idea

Holochain has two deployment stories.
Holonix gives developers a Nix environment, and HolOS gives production edgenodes an appliance image you flash and run.
Nothing in between lets you describe a node declaratively and deploy it to commodity hardware.

nixos-holochain is that middle path: NixOS modules you import into a configuration you own.
You write the node in Nix, `nixos-rebuild` makes it so, and every change is a generation you can roll back.
The repository ships modules, packages, observability, templates and one neutral example.
It never ships a particular organisation's machines: a fleet is a flake of its own that takes this repository as an input.

## The system at a glance

Figure 1 shows who and what surrounds the repository.
The text under it says the same thing in words.

```
  Operator ──────────── edits ──────────▶  Your flake
  (you, or anyone                          flake.nix + hosts/
   running a fleet)                                │
                                                   │ takes as input, pinned to a tag
                                                   ▼
        holonix ─────── Holochain, hc ───▶  nixos-holochain
        (Holochain builds,                  modules, line registry,
         binary cache)                      observability, templates
                                                   │
        Moss and wdocker ──── Moss lines ───────────┤
                                                   │ nixos-rebuild, or colmena for many
                                                   ▼
                                            Your NixOS machines
                                            conductor, lair, hApps,
                                            metrics, optional Grafana

        GitHub: CI, the book on Pages, the tag and its release note
```

*Figure 1: nixos-holochain in its surroundings.*
The text version follows.

- An **operator** edits their own flake and deploys it to their own machines.
- That flake takes **nixos-holochain** as an input, ideally pinned to a release tag.
- nixos-holochain takes the Holochain builds and `hc` from **holonix**, and the Moss `wdocker` builds from the Moss releases it pins.
- The result is **NixOS machines** that run a conductor, its keystore, the hApps you named, their metrics, and on one machine Prometheus and Grafana.
- **GitHub** runs CI, publishes this book, and turns a tag into a release note taken from `CHANGELOG.md`.

Figure 2 opens the repository itself.

```
  flake.nix ─── imports ───▶  nix/   one flake-parts file per family of outputs
                                │
         ┌──────────────────────┼───────────────────────┬──────────────────┐
         ▼                      ▼                       ▼                  ▼
     modules/              packages/ and           observability/     templates/
     holochain  node       nix/lines.nix           exporter, jq,      examples/
     moss       Moss nodes line registry:          rules, dashboards  (what an
     fleet      for a fleet "0.6" "0.7"            and their tests    adopter copies)
                           "moss-0.15" "moss-0.16"
         └──────────────────────┴───────────────────────┴──────────────────┘
                                │
                                ▼
                  tests/   one file per check, VM tests included
                  docs/    this book; module-options.md is generated
```

*Figure 2: inside the repository.*
The text version follows.

- `flake.nix` holds the inputs and the list of parts, and nothing else.
- `nix/` holds one file per family of outputs: modules, templates, packages, checks, docs.
- `modules/` holds the NixOS modules in three layers: what one machine runs, the Moss nodes, and what one machine runs for the others.
- `nix/lines.nix` is the line registry, which says which packages go together.
- `observability/` is everything that writes a `holochain_*` series or draws one.
- `templates/` and `examples/` are what an adopter copies.
- `tests/` has one file per check, and `docs/` is this book.

## The decisions behind it

The shape above comes from an architecture review before the first community release.
Each decision is recorded in full in an [architecture decision record](adr/README.md), and the table gives the outcome in one line.
ADR-005 to ADR-017 record the earlier decisions about the toolchain, the installer and the metrics.

| Decision | Outcome | Record |
|---|---|---|
| Split `flake.nix` | `flake.nix` keeps the inputs, and flake-parts files under `nix/` hold the outputs. Every check has its own file under `tests/`. | [ADR-018](adr/0018-split-flake-nix.md) |
| Three module layers | Modules live in `modules/holochain`, `modules/moss` and `modules/fleet`, and nothing specific to one organisation is exported. | [ADR-019](adr/0019-three-module-layers.md) |
| Where a private fleet lives | An organisation's own hosts, workshop material and hApps live in a private repository. This repository keeps generic modules and a neutral example. | [ADR-020](adr/0020-fleet-in-a-private-repository.md) |
| A registry of lines | A host picks a Holochain or Moss line by name, and the registry names every package of that line. | [ADR-021](adr/0021-line-registry.md) |
| Observability is one unit | The exporter, its jq programs, the recording rules, the dashboards and their tests sit together in `observability/`. | [ADR-022](adr/0022-observability-unit.md) |
| A fleet layer | The admin plane and remote access are generic modules in `modules/fleet`. | [ADR-023](adr/0023-fleet-layer.md) |
| Several Moss nodes per machine | Moss nodes are named instances, each with its own unit, user, data directory and line. | [ADR-024](adr/0024-moss-node-instances.md) |
| One option namespace | Every option lives under `services.holochain.<part>`, with aliases for the old paths for one release. | [ADR-025](adr/0025-one-option-namespace.md) |
| Order of work | The flake split went first, and the open branches were rebased on it. | [ADR-026](adr/0026-order-of-work.md) |
| What is sensitive in a fleet | Credentials are files read at run time and never enter git. The map of a fleet (addresses, public names, open ports) is what a private repository protects. | [ADR-027](adr/0027-fleet-secrets.md) |
| The public history | The history is kept as it is, because it holds topology and no credential. | [ADR-028](adr/0028-keep-public-history.md) |
| What v0.1.0 means | The first community release: generic modules, a neutral example, frozen option names and a publication guard. | [ADR-029](adr/0029-v0-1-0-community-release.md) |
| The option prefix | `services.holochain.*`. | [ADR-030](adr/0030-option-prefix.md) |

## Repository layout

Every path below exists in the tree.

```
flake.nix                          inputs, and the list of parts under nix/
nix/                               one flake-parts file per family of outputs
├── modules.nix                    nixosModules, and the line registry passed to each as `holochainLines`
├── lines.nix                      the line registry
├── templates.nix                  templates: minimal, fleet
├── configurations.nix             nixosConfigurations: minimal-vm, observability-vm
├── shared.nix                     per-system bindings the other parts share
├── packages.nix                   packages
├── moss.nix                       the x86_64-only Moss packages and checks
├── docs.nix                       the option reference behind packages.options-doc
├── checks.nix                     checks: one line each, pointing at tests/
├── falsifiers.nix                 tests that must fail, to show the checks can fail
└── dev-shell.nix                  devShells.default
modules/
├── holochain/                     the node layer: what one machine runs
│   ├── holochain-edgenode.nix         conductor, lair, hApp installer, metrics
│   ├── holochain-services.nix         the services a node runs, by name, for the dashboards
│   ├── holochain-http-gateway.nix     optional: HTTP gateway in front of the conductor
│   ├── holochain-bootstrap.nix        optional: Kitsune2 bootstrap and relay server
│   ├── holochain-windtunnel.nix       optional: lend the machine to the Foundation's Wind Tunnel cluster
│   └── default.nix                    aggregator for the modules above and the Grafana module
├── moss/                          the Moss layer, not in `default`
│   ├── nodes.nix                      services.holochain.moss.nodes.<name>
│   ├── holochain-moss-node.nix        the single node's old options, as aliases of the instance `moss-node`
│   └── moss-node-names.jq             the names file the exporter reads for a Moss node
├── fleet/                         the fleet layer: what one machine runs for the others
│   ├── holochain-grafana.nix          Prometheus and Grafana
│   ├── admin-plane.nix                Headscale and a public Grafana behind nginx with ACME
│   └── remote-access.nix              the Tailscale client logged into the fleet's Headscale
└── renamed-options.nix            the pre-v0.1.0 option paths, aliased for one release
observability/                     everything that writes or draws a holochain_* series
├── exporter.nix                   the one program that writes the series, for any conductor
├── families.jq                    the one place each family's HELP and TYPE are written
├── conductor-metrics.jq           dump-network-stats to Prometheus text
├── conductor-counters.jq          running totals across closed connections
├── dht-metrics.jq                 per-DHT series and names
├── service-readings.nix           the holochain_service_* series
├── rules.nix                      the recording rules every dashboard reads
├── dashboards/                    the five provisioned Grafana dashboards
├── dashboards-moss/               the Moss node's page
└── tests/                         the metrics and dashboard checks, beside what they test
packages/                          hc-http-gw per line, the bootstrap server, Moss wdocker
templates/minimal/                 nix flake init -t …#minimal: one edgenode
templates/fleet/                   nix flake init -t …#fleet: five nodes, Grafana, a Colmena hive, a live ISO
examples/community-node/           two nodes on one network seed, Grafana on the first
tests/                             one file per check, with fixtures
scripts/                           holoport-install.sh, changelog-section.sh
docs/                              this book, built with mdBook from book.toml
```

## Three module layers

The layers follow who a module serves.

| Layer | Directory | What it holds |
|---|---|---|
| Node | `modules/holochain` | What one machine runs: the edgenode, its services list, the HTTP gateway, the bootstrap server, the Wind Tunnel runner. |
| Moss | `modules/moss` | Moss always-online nodes, several per machine. |
| Fleet | `modules/fleet` | What one machine runs for the others: Prometheus and Grafana, the admin plane, remote access. |

`nixosModules.default` imports the node layer and the Grafana module.
The admin plane, remote access and the Moss nodes are exported on their own, because one machine per fleet runs the admin plane and opens ports 80 and 443, and each Moss node runs a conductor of its own.

Import only the modules you need. The HTTP gateway and Moss nodes import
`holochain-edgenode` for its options without starting a conductor.
Set `services.holochain.edgenode.enable = true` for the gateway. Moss readings
also require `services.holochain.edgenode.nodeExporter.enable = true`. A Moss
node can run alone with `metrics.enable = false`.

`checks.nixosModulesEval` evaluates each export on its own, first with its defaults and then with a minimal enabled configuration.
`checks.layout` fails when an exported module lives outside the three directories, or when its path names an organisation.

## One option namespace

Every option lives under `services.holochain.<part>`.

| Part | Module | What it configures |
|---|---|---|
| `edgenode` | `holochain-edgenode` | The conductor, the keystore, the hApp installer, the node's own metrics. |
| `gateway` | `holochain-http-gateway` | The HTTP gateway. |
| `bootstrap` | `holochain-bootstrap` | The bootstrap and relay server. |
| `windtunnel` | `holochain-windtunnel` | The Wind Tunnel runner. |
| `services` | `holochain-services` | The services a node lists, and their health checks. |
| `moss` | `holochain-moss-node` | `moss.nodes.<name>` and `moss.dashboard`. |
| `fleet.grafana` | `holochain-grafana` | Prometheus and Grafana for a fleet. |
| `fleet.adminPlane` | `admin-plane` | Headscale and a public Grafana. |
| `fleet.remoteAccess` | `remote-access` | The Tailscale client. |

Module names, unit names and per-package option names did not change.

The paths used before v0.1.0, such as `services.holochain-edgenode` and `services.admin-plane`, still evaluate.
`modules/renamed-options.nix` aliases each of them to its new path with a warning that names the new one.
The aliases go in the release after v0.1.0.
`tests/fixtures/option-renames.txt` lists every rename, and `checks.optionAliases` proves that a host written with the old paths is the same system as one written with the new paths.
The [module options](module-options.md) reference is generated from the declarations, so it never lists a path the modules do not declare.

## Lines: Holochain and Moss versions by name

A line is a set of packages that belong together.
`nix/lines.nix` holds one record per line, and `nix/modules.nix` hands the registry to every exported module as the argument `holochainLines`.
Because the packages come from this flake, your own flake needs no holonix input.

| Line | Kind | Packages in the record |
|---|---|---|
| `"0.6"` | conductor | `holochain`, `hc`, `gateway`, `bootstrap` (Holochain 0.6.3) |
| `"0.7"` | conductor | `holochain`, `hc`, `gateway`, `bootstrap` (Holochain 0.7.x), the default |
| `"moss-0.15"` | moss | `wdocker`, no bootstrap (Moss 0.15, Holochain 0.6.1) |
| `"moss-0.16"` | moss | `wdocker`, `bootstrap` (Moss 0.16, Holochain 0.7.1 with mDNS) |

A host picks a line by name:

```nix
services.holochain.edgenode.line = "0.6";
```

`services.holochain.edgenode.line` takes the conductor lines, and `services.holochain.moss.nodes.<name>.line` takes the Moss lines.
The packages follow from the line: the conductor, `hc` and the HTTP gateway's default.
The bootstrap server has its own `package` option, whose default is the 0.6 build, and the registry names the 0.7 build for a 0.7 network.

`package` and `hcPackage` stay as overrides.
When a host sets `package` and leaves `line` unset, `line` follows that package, so a host written before the registry evaluates unchanged.
A package from another line than `line` is refused at evaluation, with both lines named.
That is the point of the registry: which packages go together is a fact about the line, so a mismatch fails at build time and not on the machine.

### What differs between the 0.6 and 0.7 lines

Everything that differs is derived from one value, the version of the conductor package, and both lines are exercised by real VM tests (`vmTest` and `vmTestWithHapp` on 0.7, `vmTest-0_6` and `vmTestWithHapp-0_6` on 0.6).
Three things differ, and nothing else does.

**1. The network section.**
The keys below were read from `holochain --create-config` on each line, then confirmed by booting a conductor on the result.

```yaml
# 0.6 (verified on 0.6.3)
network:
  bootstrap_url: https://dev-test-bootstrap2.holochain.org
  signal_url: wss://dev-test-bootstrap2.holochain.org
  relay_url: https://use1-1.relay.n0.iroh-canary.iroh.link./
```

```yaml
# 0.7 (verified on 0.7.0)
network:
  bootstrap_url: https://dev-test-bootstrap2.holochain.org/
  relay_url: https://use1-1.relay.n0.iroh-canary.iroh.link./
```

`network.signal_url` was removed from the 0.7 schema.
The module keeps `signalUrl` as an option, ignores it from 0.7, and warns when it is set there.
`relay_url` is required on both lines: a 0.6.3 conductor given only `bootstrap_url` and `signal_url` refuses to start.

Neither pair is a production endpoint.
`dev-test-bootstrap2` and the iroh canary relay are development infrastructure, and no production bootstrap or relay is documented for either line.
Point `bootstrapUrl` and `relayUrl` at your own for a real deployment, and see `holochain-bootstrap` to run one.

**2. The admin CLI.**
From 0.7, admin calls go through `hc client call --port <p>`.
On 0.6 that subcommand does not exist, and the equivalent is `hc sandbox call --running <p>`.
Below that prefix the two lines are identical, so the installer only makes the prefix version-aware.

**3. The HTTP gateway release.**
The gateway links the conductor's client libraries, so a build cannot straddle the lines.
Upstream publishes one gateway line per Holochain line, and the registry names the right one in each record (see [The HTTP gateway](http-gateway.md)).

## Units a node creates

| Unit | Type | Condition |
|---|---|---|
| `holochain-conductor.service` | notify (simple when `useSystemdNotify = false`) | `edgenode.enable` |
| `holochain-happ-installer.service` | oneshot, `RemainAfterExit`, runs every boot | `edgenode.happs` is not empty |
| `prometheus-node-exporter.service` | simple | `edgenode.nodeExporter.enable`, or `fleet.grafana.enable` |
| `holochain-conductor-metrics.service` and `.timer` | oneshot, driven by the timer | `edgenode.conductorMetrics.enable` |
| `grafana.service` and `prometheus.service` | simple | `fleet.grafana.enable` |
| `holochain-http-gateway.service` | simple, `DynamicUser`, restarts until the conductor answers | `gateway.enable` |
| `podman-wind-tunnel-runner.service` | simple, from `virtualisation.oci-containers` | `windtunnel.enable` |
| `holochain-bootstrap.service` | simple, `DynamicUser` | `bootstrap.enable` |
| `holochain-service-health.service` and `.timer` | oneshot every 30 s: runs each declared health check | a health check is declared and `services.textfileDirectory` is set |
| `holochain-moss-<name>.service`, one per instance | simple, its own user, the password as a credential | `moss.nodes.<name>` |
| `holochain-moss-<name>-join.service` | oneshot, joins the group of `inviteFile` once | `moss.nodes.<name>.inviteFile` |
| `holochain-moss-<name>-metrics.service` and `.timer` | oneshot every 30 s: the exporter under the name `Moss <name>` | `moss.nodes.<name>.metrics.enable` |

All the option paths in the Condition column are under `services.holochain`.
The instance `moss-node` keeps its user `moss-node` and its conductor name `Moss`, so a machine that migrates from the single-node options keeps its keystore and its group.

```
network-online.target
    └── holochain-conductor.service        notify: active once the conductor is ready
            ├── holochain-happ-installer.service   oneshot, every boot, idempotent
            └── holochain-conductor-metrics.timer
                    └── holochain-conductor-metrics.service   oneshot, every 30 s
```

## State separation

- **The Nix store** (`/nix/store`) is immutable, shared and garbage collected.
  It holds all binaries, configurations and scripts.
- **The data directory** (`/var/lib/holochain` by default) is mutable and persistent.
  It holds the conductor's state, the lair keystore and the DHT data.

A `nixos-rebuild switch` never touches the data directory, so rollbacks are safe.

## The conductor

The module writes the conductor's configuration from options.
This is what it writes on the 0.7 line:

```yaml
data_root_path: /var/lib/holochain
keystore:
  type: lair_server_in_proc
  lair_root: /var/lib/holochain/ks
admin_interfaces:
  - driver:
      type: websocket
      port: 4444
      allowed_origins: "*"
network:
  bootstrap_url: https://dev-test-bootstrap2.holochain.org/
  relay_url: https://use1-1.relay.n0.iroh-canary.iroh.link./
```

`allowed_origins` is the string `*`, not `Any`.
`holochain --create-config` prints a Rust `Debug` line with `Any`, and that value serializes to `'*'` in the YAML.

Four options add keys only when set, so the default configuration is unchanged by them.

| Option | Renders | Lines |
|---|---|---|
| `relayAllowPlainText` | `network.advanced`, merged by the conductor under the keys it sets itself | both |
| `requestTimeoutS` | `network.request_timeout_s` | both |
| `dbSyncLevel` | top-level `db_sync_level` (`Full`, `Normal`, `Off`) | 0.7 only, warned and dropped below it |
| `wasmBackend` | top-level `wasm_backend` (`cranelift`, `LLVM`, `wasmi`) | 0.7 only, warned and dropped below it |

`checks.edgenodeConfigRender` renders all four on each line and starts that line's conductor on the result.

### `dataDir` has a length limit

The lair keystore listens on a unix socket at `${dataDir}/ks/socket`, and unix socket paths are capped at 108 bytes.
A deep `dataDir` makes the conductor exit during startup with `path must be shorter than SUN_LEN`, a message that never mentions the configuration.
The default `/var/lib/holochain` is safe, and an assertion keeps `dataDir` under `/var/lib/`.
If you relocate the data directory, keep it short.

### The lair passphrase and readiness

`lair_server_in_proc` wants a passphrase, and a NixOS service has nobody to type one.
The unit's `preStart` generates `${dataDir}/lair-passphrase` (mode 0600, 32 random bytes, base64) the first time and reuses it from then on.
`holochain --piped` reads it from stdin.
The file lives in the unit's `StateDirectory`, so it is neither world-readable nor lost on a rebuild, and the keystore opens again after a reboot with nobody present.
`vmTestWithHapp` proves this by cold-booting the VM and re-checking the installed app.

The unit runs as `Type = "notify"`: the conductor tells systemd when it is ready, so the unit is active when the admin interface is usable and not merely when the process exists.
`TimeoutStartSec` is 600 s, because an unaccelerated VM needs around 80 s.
Set `useSystemdNotify = false` to fall back to `Type = "simple"`.

## The hApp installer

The installer is a oneshot that runs on every boot, so each call has to tolerate having been made already.
These are the calls, with the flags read from `hc client call <cmd> --help` on 0.7 (`hc sandbox call --running <port>` replaces the prefix on 0.6):

```
hc client call --port <adminPort> install-app --app-id <id> <path-to.happ> [network-seed]
hc client call --port <adminPort> enable-app <id>
hc client call --port <adminPort> add-app-ws <appPort> --allowed-origins '*'
hc client call --port <adminPort> list-apps
hc client call --port <adminPort> list-app-ws
```

The three mutating calls behave differently when repeated, which is why the script is not a straight list.

| Call | Repeated on an installed node | The installer's response |
|---|---|---|
| `install-app` | fails with `AppAlreadyInstalled`, exit 1 | guarded by `list-apps` |
| `enable-app` | succeeds, exit 0 | run every time, which keeps the app enabled |
| `add-app-ws` | fails with `AddrInUse`, exit 1 | guarded by `list-app-ws` |

### A failed call is not a failed install

Installing or enabling a hApp makes the conductor compile its wasm.
On a small machine that takes longer than the admin client's own deadline, and the call returns `Websocket error: Timeout` while the conductor carries on.
So the installer does not trust a call's exit status.
It runs `install-app` and `enable-app` tolerantly, then polls `list-apps` for the outcome it wanted, and fails the unit only if the app never appears or never reaches `enabled` within `installerTimeout`.

## Moss nodes: several per machine

`services.holochain.moss.nodes.<name>` runs one Moss always-online node per group.
Each instance has its own unit, user, data directory and Moss line, so a group on Moss 0.15 and a group on Moss 0.16 share one machine.

```nix
services.holochain.moss.nodes.community = {
  line = "moss-0.16";
  passwordFile = "/var/lib/secrets/moss-community-password";
  inviteFile = "/var/lib/secrets/moss-community-invite";
};
```

The password and the invite are files read at run time.
The invite is the group's network seed, so it never reaches the Nix store or the journal.
[Moss always-online node](moss-node.md) has the options, the join step and the migration from the single node.

## The fleet layer

A fleet is the machines that watch and reach each other.
Three modules in `modules/fleet` serve it.

- **`holochain-grafana`** runs Prometheus and Grafana on the monitor node and provisions the data source, the recording rules and the five dashboards.
  Grafana needs `adminPasswordFile`, a root-owned file outside the Nix store that systemd hands to Grafana as a credential.
  No option takes a password in clear.
- **`admin-plane`** runs Headscale behind nginx with ACME, optionally Grafana on a public name, and a check that a public name still resolves to the site.
  See [Admin plane](admin-plane.md).
- **`remote-access`** is the Tailscale client logged into the fleet's Headscale.
  It names no server of its own, so remote access needs `loginServer`: the module refuses to evaluate when it is enabled without one.

Credentials are files on the machine, such as the Grafana password, the lair passphrase, the Headscale pre-auth key and the Moss password.
None is committed or enters the Nix store.
`secrets/` is ignored by git except for `*.example` files, which document the layout.

## Observability

One unit, `observability/`, holds everything that writes a `holochain_*` series or draws one, because a new series touches the exporter, its jq programs and the dashboards together.
A timer calls the conductor's admin API, turns the reply into Prometheus text, and writes it into node_exporter's textfile directory.
A down conductor reports `holochain_conductor_up 0` and does not disappear.
Recording rules compute every state once, so the five dashboards never compute a state themselves.
The [observability reference](observability.md) has the series, the names, the states and the services list.

## Keeping the repository publishable

The repository is public and meant to be copied, so three mechanisms keep it free of anyone's own network.

- **`checks.publicGuard`** fails when a tracked file names the organisation behind a private fleet, holds an RFC 1918 address outside `tests/`, or sits under `secrets/` without the `.example` suffix.
  Its allowlist, `tests/public-guard-allowlist.txt`, can only shrink, and it is empty.
- **`checks.layout`** fails when an exported module sits outside the three layers.
- **A private fleet repository** holds a real organisation's hosts, workshop material and hApps.
  It takes this repository as an input and pins a tag, and `examples/community-node` is the neutral example that stands in its place here.

The commit history is kept as it is ([ADR-028](adr/0028-keep-public-history.md)).

## Templates and the example

`nix flake init -t github:Sensorica/nixos-holochain/v0.1.0-rc.2#minimal` writes one edgenode, and `#fleet` writes five nodes with Grafana on the first, a Colmena hive and a live ISO.
`examples/community-node` is two nodes on one network seed with Grafana on the first, written as a flake of its own that takes this repository as an input.
It is also the system `checks.vmTestHoloportInstall` installs on a virtual disk and boots under SeaBIOS, so the example is tested, not just written.

Colmena handles SSH-based parallel deployment of a fleet: no custom daemon, no extra moving parts.

## Tests

Every module ships a NixOS VM test, built in CI, so a claim in these pages about what a module does has a test behind it.
Checks live one per file under `tests/`, and `nix/checks.nix` lists them.
The VM tests install real, published hApps fetched by hash and never committed ([ADR-012](adr/0012-nothing-binary-or-secret-in-git.md)).

| Test | Line | Bundle | sha256 |
|---|---|---|---|
| `vmTestWithHapp` | 0.7.2 | [Dino Adventure v0.3.1](https://github.com/holochain/dino-adventure/releases/download/v0.3.1/dino-adventure-v0.3.1.happ) | `d7780495ea0405c03eb7550d79d795296b49a64fb1ca55f853b6e567460057a1` |
| `vmTestWithHapp-0_6` | 0.6.3 | [Kando v0.17.5](https://github.com/holochain-apps/kando/releases/download/v0.17.5/kando.happ) | `a4cdee64fe32720077e0aade94630f24d0da5e91da33ccbe5bfd894d9d359f28` |

## What is not settled

- Secrets management for network seeds beyond files on the machine, for example sops-nix or agenix once a fleet outgrows hand-placed files ([ADR-027](adr/0027-fleet-secrets.md)).
- DHT data persistence across configuration changes.
- Conductor version upgrade paths without state loss.
- A production bootstrap and relay pair for either line, once the Holochain Foundation documents one.
  The `holochain-bootstrap` module runs your own, and it is tested over plain HTTP on a LAN, not yet with TLS.
