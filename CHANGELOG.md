# Changelog

All notable changes to nixos-holochain are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html) on the flake's public surface: module option names and defaults, flake outputs (`nixosModules.*`, `templates.*`, `packages.*`), and dashboard uids.

Below 1.0.0, a minor version may break that surface. Every such change is listed first in its version, under `### Breaking`, with what to change in a configuration that used the old form. The other headings are the standard ones, in this order when present: Added, Changed, Deprecated, Removed, Fixed, Security.

Every tag has its own section, release candidates included, and the release workflow publishes that section as the GitHub release note. How to cut a release: [`docs/releasing.md`](docs/releasing.md).

## [Unreleased]

Nothing has been released yet. This section records what `main` holds after the pull requests merged in September 2026 (#13 to #68), compared with the May 2026 tree (`aa7a5a8`) that anyone following `main` before them had.

### Breaking

- The lab's fleet is no longer part of the root flake: its five hosts, the workshop ISO and the Colmena hive moved to a flake of their own under `examples/` (#13), and then to the lab's own repository (#85). The root `nixosConfigurations` holds only `minimal-vm` and `observability-vm`, and there is no root `colmena` output.
- The workshop event profile module (#59) is no longer exported: it left with the lab's fleet, which pins this repository from outside. A node that imported it imports `holochain-edgenode` and sets `package`, `hcPackage` and `happs` itself; `examples/community-node` shows how. (#85)
- nixpkgs is pinned to `nixos-26.05` instead of following `nixos-unstable`, and holonix to `main-0.7`, so the default conductor is Holochain 0.7.0. (#13, #20)
- `services.holochain-edgenode.bootstrapUrl` and `signalUrl` default to `null` instead of `https://bootstrap.holo.host` and `wss://signal.holo.host`. `null` resolves to `https://dev-test-bootstrap2.holochain.org` for the bootstrap server (with a trailing slash from 0.7) and, below 0.7, to `wss://dev-test-bootstrap2.holochain.org` for signalling. From 0.7 `signalUrl` is ignored with a warning; use `relayUrl`. A node that kept the old defaults moves to a different bootstrap server on upgrade, so a fleet that must keep peering with nodes still on the old defaults has to set `bootstrapUrl` explicitly. (#16)
- `nixosModules.pai` and `modules/pai.nix` are removed. (#18)
- `services.holochain-http-gateway` is a new module under the old name: `listenPort` and `conductorAppPort` are gone, and the gateway listens on `address` (default `127.0.0.1`) and `port` (default `8090`) and serves only the apps and functions named in `allowedAppIds` and `allowedFns`. (#18)
- `examples/minimal`, `examples/moss-group` and `examples/developer-laptop` are removed; `nix flake init -t github:Sensorica/nixos-holochain#minimal` replaces the first. (#18)
- `services.holochain-grafana.windtunnelTargets` is removed: the Wind Tunnel runner exposes nothing to scrape. (#17)
- The Moss node's dashboard uid is `moss-node` instead of the lab-named uid it had, so a bookmark or a link to the old uid no longer opens the page. (#82)
- `services.holochain-windtunnel` is rewritten, and its options `conductorAdminPort` and `metricsPort` are removed. The old module was a placeholder that only raised a warning, so no behaviour is lost, but a configuration that sets either option no longer evaluates. (#17)
- `services.holochain-edgenode.openFirewall` no longer opens the admin port, and `allowedOrigins` now governs the app interface only. The admin interface takes its origins from the new `adminAllowedOrigins`, default `holochain_websocket`. A configuration that reached the admin API from another machine or from a browser has to open that path explicitly. (#21)
- `services.holochain-edgenode.dataDir` must be under `/var/lib/`; an assertion rejects any other path. (#21)
- `services.holochain-grafana.adminPassword` is removed, and with it the default password `workshop2026`. `adminPasswordFile` is required whenever the module is enabled, and an assertion says so when it is missing. A host that relied on the default creates `/var/lib/secrets/grafana-admin-password` (root, mode 0400) and sets `adminPasswordFile` to it. (#87)

### Added

- `nixosModules.remote-access` (`services.remote-access`: `enable`, `loginServer`, `authKeyFile`): the Tailscale client half of the admin plane, logged into the fleet's Headscale, with the tailnet interface trusted. It names no server of its own; `loginServer` is required when it is enabled. It replaces the example fleet's `hosts/remote-access.nix` and its lab-named options. (#83)
- `checks.layout`: every exported module lives under `modules/holochain`, `modules/moss` or `modules/fleet`, and no module path names the lab, with no exception since the fleet export (#85).
- `services.admin-plane.duckdns` (`enable`, `name`, `tokenFile`): ddclient keeps a Duck DNS name on the site's public IPv4, so a site with a changing address points its public names at it with a CNAME once.
- `services.admin-plane.grafana.cookieSecure` (default `true`): turn off the `Secure` flag on Grafana's session cookie on a host that must also take logins over `http://<address>:3000`, where a `Secure` cookie makes the login page loop.
- `checks.publicGuard`: CI fails on a new tracked file that names the lab (the organisation's addresses and the README's one credit line do not count), holds a LAN address outside `tests/`, or puts a non-example file under `secrets/`. Its allowlist, `tests/public-guard-allowlist.txt`, can only shrink, and is empty since the fleet and the workshop left the repository (U4, #85).
- `holochain-edgenode` installs and enables the hApps in `happs` at boot through the real admin CLI, on Holochain 0.7.0 (`hc client call`) and 0.6.3 (`hc sandbox call`), from one option set. The installer is idempotent and verifies each outcome from `list-apps`. New options: `relayUrl`, `installerTimeout`, `passphraseFileName`, `useSystemdNotify`. (#16)
- `packages.<system>.holochain-0_6` and `hc-0_6`, for fleets on the 0.6 line. (#16)
- `services.holochain-edgenode.conductorMetrics`: ten `holochain_conductor_*` series from the conductor's own `dump-network-stats`, written for node_exporter's textfile collector on both lines, with `metricsExporter.textfileDirectory`. (#17)
- `holochain-grafana` provisions the Prometheus data source and the `Holochain Fleet` dashboard (uid `holochain-fleet`), with the options `dashboards`, `scrapeInterval` (default 15 s), `adminUser` and `adminPassword`. (#17)
- `holochain-windtunnel`, formerly a placeholder, now runs the Holochain Foundation's Wind Tunnel runner image, pinned by digest and off by default; its description states what enabling it gives away. (#17)
- `holochain-http-gateway` builds `hc-http-gw` from tagged source per Holochain line (v0.4.0 for 0.7, v0.3.5 for 0.6), exposed as `packages.<system>.holochain-http-gateway` and `holochain-http-gateway-0_6`. (#18)
- Flake templates `minimal` (also `default`) and `fleet`. (#18)
- `packages.<system>.options-doc`, which generates `docs/module-options.md`; CI fails when the committed copy drifts. (#18)
- `nixosConfigurations.minimal-vm` (#16) and `observability-vm` (#17), bootable with `nixos-rebuild build-vm`.
- `holochain-grafana.adminPasswordFile` (#19) and `secretKeyFile` (#20). Without a `secretKeyFile`, Grafana's secret key is generated once at first boot and never enters the store. (#20)
- New checks built in CI: the NixOS VM tests `vmTest-0_6`, `vmTestWithHapp-0_6` (#16), `vmTestConductorMetrics-0_6`, `vmTestWindtunnel` (#17) and `vmTestGateway` (#18), and `conductorMetricsJq` (#21).
- The example fleet runs Holochain 0.6.3 with hREA happ-0.4.0-beta, Kando v0.17.5 and Requests & Offers v0.5.2, fetched by hash. The hardware stubs of the example and of the `fleet` template carry the HoloPort disk layout (GPT with a `bios_grub` partition and an ESP, GRUB for both firmwares). (#19, #21)
- `CONTRIBUTING.md`, with the VM-test and option-reference rules. (#18)
- `services.holochain-edgenode.binaryCache.enable`, on by default: a host importing the module gets the Holochain Foundation cache (`holochain-ci.cachix.org`) and its key in `nix.settings`, so `holochain` and `hc` download prebuilt after the first switch. (#34)
- Per-DHT series from `dump-network-metrics --include-dht-summary`: `holochain_dht_*`, one set per cell, labelled `conductor`, `app_id`, `role` and `dna`, and named for dashboards by `holochain_dht_info` and `holochain_app_info`, from the new `happs.<id>.displayName` and `roleNames`. (#47, #63)
- `packages.<system>.holochain-conductor-exporter` and `holochain-conductor-exporter-0_6`, the one program that writes `holochain_*` series for any conductor on a machine. Every series carries a `conductor` label, from the new `conductorMetrics.name` (default `"Holochain"`). (#63)
- `holochain-grafana`: recording rules that compute every state once (`modules/holochain-rules.nix`), with their thresholds in `states`; `scrapeTargets` as an attribute set keyed by node name, with an optional `site` (a list still works); `overviewUnits` with the name a person reads for each unit; and `room`. (#35, #64)
- Five dashboards, each titled with its reader's question and all tagged `holochain`: `holochain-home` ("What is this machine running?", Grafana's home page, opening on the machine Grafana runs on), `holochain-now`, `holochain-fleet` (now "Which Holochain node needs attention?"), `holochain-node` and `holochain-network`. (#35, #65, #67)
- `services.holochain-services`: every module lists the units it installs, by name and with the version it runs, and the dashboards show each one's state; a timer reads the bootstrap server's `/health`. (#66, #67)
- `nixosModules.holochain-bootstrap`, the Kitsune2 bootstrap and relay server as a service, with `packages.<system>.bootstrap-srv` and `bootstrap-srv-0_6`. The edgenode gains `relayAllowPlainText`, `requestTimeoutS`, `dbSyncLevel` and `wasmBackend`. (#62)
- `examples/community-node`: two nodes that run one hApp on one network seed, with Grafana on the first. CI evaluates it against the checkout, and `vmTestHoloportInstall` installs and boots its `node-01`. (#41, #85)
- `packages.x86_64-linux.wdocker-0_15`, Moss `wdocker` from tag v0.15.8 with the Holochain 0.6.1 it pins (#60), and `nixosModules.holochain-moss-node`, a Moss group's always-online node as a service, with its readings and its Grafana page (#67). Not part of `nixosModules.default`.
- The Moss pilot's always-online node and bootstrap server ([nondominium#166](https://github.com/Sensorica/nondominium/issues/166), #122). `packages.x86_64-linux.wdocker-0_16` is wdocker 0.16.0-rc.4 with the patched Holochain `holochain-0.7.1-mdns.8` the pilot's Moss runs, and `bootstrap-srv-0_7_1` is the stock 0.7.1 `kitsune2-bootstrap-srv`. `services.holochain-moss-node` gains `inviteFile` (a oneshot unit joins the group once from a root-only file, with the invite kept out of the store and the journal), `profileName`, `nodeDescription`, `bootstrapUrl`, `relayUrl` and `metrics.enable`; `services.holochain-bootstrap` gains `nginx` (nginx and ACME in front of the server). The checks `vmTestPilotNode` and `pilotNodeAcmeWiring` are built in CI. See `docs/pilot-node.md`.
- `packages.x86_64-linux.holoport-install`, which erases one disk, lays it out as ADR-017 says and installs a system that boots on legacy BIOS and on UEFI. (#61)
- More checks built in CI: the VM tests `vmTestWdocker` (#60), `vmTestHoloportInstall` (#61), `vmTestBootstrap` (#62), `vmTestServices` and `vmTestServices-noBootstrap` (#66) and `vmTestMossNode` (#67); without a VM, `edgenodeBinaryCache` (#34), `dhtMetricsJq` (#47), `edgenodeConfigRender` (#62), `metricsHelpAgreement`, `metricsNameShape` and `edgenodeNamesWiring` (#63), `holochainRules` and `grafanaProvisioning` (#64), `dashboardLabels`, `dashboardWords` and `dashboardQueries` (#65), `moss-dashboard` and `moss-names` (#67).
- `vmTestConductorMetrics-0_7`, the conductor-metrics VM test on the 0.7 line, and `vmTestConductorRestart`, which stops, restarts and kills the edgenode conductor and checks that its lair keystore opens again with the same files and passphrase and its app interface answers (#53). The metrics tests now also read the raw `dump-network-stats` reply of their line and assert the shape the exporter parses.
- The MIT `LICENSE` (#36); `SECURITY.md`, issue forms and a pull request template (#48); this changelog and a tag-driven release workflow (#49); the design record in `docs/adr/` (#51); and the documentation book, built from `docs/` and published at <https://sensorica.github.io/nixos-holochain/> (#67).

### Changed

- The exporter, its jq programs, the recording rules, the `holochain_service_*` readings, the dashboards and their checks live in one `observability/` unit (AD5). `packages.<system>.holochain-conductor-exporter` keeps its name; only its source moved. (#82)
- The modules live in three layers: `modules/holochain/` (what one node runs), `modules/moss/` and `modules/fleet/` (the admin plane, Grafana and its recording rules). A consumer importing them through `nixosModules` sees no change: the names, the options and every derivation path are the same, except the option reference's file links.
- `flake.nix` holds only the inputs and the list of parts: packages, modules, templates, checks and docs are flake-parts modules under `nix/`, and every check has its own file under `tests/`. The outputs are unchanged: `nix flake show` is byte-identical and every derivation path is the same, except `checks.moss-dashboard`, which reads the whole source tree and so moves with any change.
- The VM tests that existed in May are rewritten. `vmTest` boots the 0.7 conductor and checks through the admin CLI that it answers and logs no errors. `vmTestWithHapp` was defined only when a `happs/windtunnel.happ` was present, and no commit ever carried one; it now installs Dino Adventure v0.3.0, fetched by hash, and checks it is installed exactly once, before and after a reboot. (#16) `vmTestGrafana` runs the whole observability path on one node, from the conductor's own stats to the dashboard. (#17)
- The conductor runs with `Type = "notify"` and reads its lair passphrase from a 0600 file in its state directory; its `network` section follows the line (`signal_url` below 0.7, `relay_url` on both). (#16)
- Grafana reads `adminPasswordFile` and `secretKeyFile` as systemd credentials, so the files can be root-owned 0400; both options reject Nix store paths. (#21)
- The boot loader moved out of the placeholder `hardware-configuration.nix` files into `configuration.nix` and `hosts/common.nix`, so replacing a stub with `nixos-generate-config` output keeps it. `#minimal` targets a stock UEFI install with systemd-boot. (#21)
- The fleet template and the example put one `operatorKeys` list on the operator account and on root, so Colmena can log in. (#21)
- The example fleet's lock follows `main` after the stack instead of the May tree. (#23)
- The `holochain_conductor_*_total` counters are running totals across closed connections instead of sums over the connections open at that moment, and the metrics timer also calls `list-apps` and `dump-network-metrics`. (#35, #47)
- `nixosModules.default` also imports `holochain-bootstrap`, which is off until enabled. (#62)
- The root `flake.lock` takes nixpkgs `nixos-26.05` at `3c1b4ae` (2026-12-05) instead of `f5c082a` (2026-09-25), and CI installs Nix with `cachix/install-nix-action@v32` instead of `v31`. (#52)
- `vmTestHoloportInstall` installs `node-01` of `examples/community-node` (Holochain 0.7, one hApp, Grafana) instead of the lab's event node. (#85)

### Fixed

- A Moss group the join left disabled is enabled before the node restarts. On a slow machine `join-group` installs the group app and then fails to enable it, so the group stayed `DISABLED` for good and the pilot test failed on CI. Until the join's restart is recorded, the join unit runs `enable-group` on every disabled group; after that a disabled group is the operator's choice and stays so. (#120)
- The Moss node's join unit restarts the node once after the group is installed, whichever way it got there. `join-group` can exit with an error after installing the group, and the retry then found the group and skipped the restart, so Moss did not see the node online. The reason wdocker gave now reaches the journal, with the invite and long tokens redacted. (#106)
- `nixosModules.default` evaluates again: after the `flake.nix` split it imported `nix/modules`, a path that does not exist. A new `checks.nixosModulesEval` evaluates every exported module in a minimal system, so an import that stops resolving fails CI.
- The hApp installer treats a failed `list-apps` while the conductor compiles wasm as "not yet" instead of ending the unit, and no fixed start timeout caps `installerTimeout`. (#16, #21)
- The metrics jq sums `blocked_message_counts` at any depth; it used to write a JSON object into the textfile, which made node_exporter drop every `holochain_*` series. (#21)
- The gateway's `--address` is shell-escaped. (#21)
- The metrics timer no longer hands the whole `list-apps` reply to jq as one argument, which Linux caps at 128 KiB: a large reply stopped the script before it wrote anything. (#47)
- `services.admin-plane.dnsDrift.textfileDirectory` defaults to `services.holochain-services.textfileDirectory`, the directory the edgenode's or the monitor's node_exporter reads, else `/var/lib/prometheus-node-exporter-text-files`. Its old fallback, `/var/lib/prometheus-node-exporter-text`, is a directory no collector reads, so on an admin plane without an edgenode the drift metric was never scraped. (#88)

[Unreleased]: https://github.com/Sensorica/nixos-holochain/commits/main
