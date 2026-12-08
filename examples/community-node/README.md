# Two community nodes

Two machines, `node-01` and `node-02`, that run the same hApp on one network seed, so they hold one DHT between them.
`node-01` also runs Prometheus and Grafana and draws both nodes.
It is a flake of its own that takes `nixos-holochain` as an input, the way any community's fleet does.
Like the templates, it carries no `flake.lock`: your copy writes one on its first evaluation, and you commit that.

## Layout

```
.
├── flake.nix                     # inputs and the two nixosConfigurations
└── hosts/
    ├── common.nix                # boot layout, operator account, the hApp and its seed
    ├── node-01/
    │   ├── configuration.nix     # adds Grafana and Prometheus
    │   └── hardware-configuration.nix   # placeholder, replace per machine
    └── node-02/
        ├── configuration.nix
        └── hardware-configuration.nix   # placeholder, replace per machine
```

## Make it yours

1. Copy this directory out of the repository and pin `nixos-holochain` to a release tag in `flake.nix`.
2. Rename the hosts (directories, the list in `flake.nix`, `networking.hostName` and node-01's `scrapeTargets`).
3. Pick your hApps and your network seed in `hosts/common.nix`; every node that shares the seed joins the same network.
4. Paste your SSH public key into `operatorKeys` in `hosts/common.nix`.
5. Replace each placeholder `hardware-configuration.nix` with `nixos-generate-config --show-hardware-config` output from that machine.
6. On node-01, write Grafana's admin password root-only to `/var/lib/secrets/grafana-admin-password` before the first switch.

## Evaluate and deploy

```bash
nix flake check --no-build
nix eval .#nixosConfigurations.node-01.config.system.build.toplevel.drvPath
sudo nixos-rebuild switch --flake .#node-01
```

The disk layout in the placeholder hardware files boots on legacy BIOS and on UEFI.
On a Holoport, `nix run github:Sensorica/nixos-holochain#holoport-install -- /dev/sda ./examples/community-node#node-01` lays the disk out and installs `node-01` (see the deployment guide, "Installing on a Holoport").
The module repository's `holoport-install` VM check installs and boots exactly this `node-01`.

For five machines, a Colmena hive and a live ISO, start from the `fleet` template instead: `nix flake init -t github:Sensorica/nixos-holochain#fleet`.
