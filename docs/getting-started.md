# Getting started

This page takes you from a freshly installed NixOS machine to a running Holochain conductor, using the `#minimal` template.
You need one machine, a network connection, and its console or an SSH session.
No prior Nix flake experience is assumed.

At the end, the machine runs `holochain-conductor.service` at boot, with its admin interface on port 4444 on loopback.
If you name a hApp, it is installed on first boot and the app interface is attached on port 8888, also on loopback.
A node with no hApp has no app interface.

Every command here uses the tag `v0.1.0-rc.1`, so your node builds from a fixed version of the modules and not from whatever `main` holds today.

## 1. Start from NixOS

Install NixOS 26.11 with the official installer.
The template boots with systemd-boot, which is what the installer sets up on a UEFI machine.
On a legacy-BIOS machine, read [the template's README](templates/minimal.md#firmware-assumption) before you switch.

If the installer fails, [Rescuing an install from another machine](deployment.md#rescuing-an-install-from-another-machine) takes the install over from a laptop by SSH.

## 2. Turn on flakes for this shell

A fresh NixOS has flakes disabled.
Enable them for the current shell only:

```bash
export NIX_CONFIG="experimental-features = nix-command flakes"
```

Step 4 makes flakes permanent on the machine.
`sudo nixos-rebuild --flake` does not depend on this setting, because it enables flakes for its own run.

## 3. Create the flake

Work in a new directory that is not a git repository:

```bash
mkdir edgenode && cd edgenode
nix flake init -t github:Sensorica/nixos-holochain/v0.1.0-rc.1#minimal
```

Before it writes anything, Nix asks whether to trust the binary cache settings the module repository declares (`extra-substituters` and `extra-trusted-public-keys`).
Answer N to every question, or press Enter.
The warnings that follow are expected, and step 5 passes the cache explicitly.

This writes `flake.nix`, `configuration.nix`, a placeholder `hardware-configuration.nix` and a `README.md`.

The template's `flake.nix` takes the modules from `github:Sensorica/nixos-holochain`, which follows `main`.
Pin it to the tag you initialised from.
In `flake.nix`, change this line:

```nix
nixos-holochain.url = "github:Sensorica/nixos-holochain/v0.1.0-rc.1";
```

The template at this tag was written for NixOS 26.05, and step 1 installed 26.11.
Set both of its release numbers to 26.11.
In `flake.nix`:

```nix
nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
```

In `configuration.nix`:

```nix
system.stateVersion = "26.11";
```

On a machine you installed with an earlier release, leave `system.stateVersion` at that release.

Then replace the placeholder hardware configuration with this machine's.
Without that, the next boot looks for disks by labels this machine may not have:

```bash
sudo nixos-generate-config --show-hardware-config > hardware-configuration.nix
```

## 4. Edit `configuration.nix`

The template's `configuration.nix` becomes the machine's whole system configuration.
It replaces `/etc/nixos/configuration.nix`, which stops being read.
Carry over anything from that file you still need, such as networking beyond wired DHCP, the locale and the keyboard layout.

**Carry over your own account, or you lose it on the first switch.**
The account you created in the installer is declared in `/etc/nixos/configuration.nix`, and NixOS removes a previously declared user that the new configuration no longer declares.
The template declares only `operator`, which has no password and no SSH key until you give it one.
Copy your `users.users.<your-name>` block from `/etc/nixos/configuration.nix` into this file, and keep `extraGroups = ["wheel"]` so you still have `sudo`.
Or make sure you can log in as `root` on the console before you switch.

Then make these changes:

1. Paste your SSH public key into `users.users.operator.openssh.authorizedKeys.keys`.
   Without it, the `operator` account has no way in over SSH.

2. Keep flakes on after the switch, by adding this inside the top-level attribute set:

   ```nix
   nix.settings.experimental-features = ["nix-command" "flakes"];
   ```

   The Holochain Foundation's binary cache needs no line of its own: `services.holochain.edgenode.binaryCache.enable` is on by default, and declares it for later rebuilds.

3. Optionally, name a hApp to install on first boot by uncommenting the `happs` block.
   `src` is a `.happ` file in this directory, or a `pkgs.fetchurl` of one.
   `networkSeed` puts the app on its own network.
   [`happs/README.md`](https://github.com/Sensorica/nixos-holochain/blob/main/happs/README.md) has a ready fetch-by-hash block for Dino Adventure, a Holochain Foundation demo app built for the 0.7 line this template runs.
   To use `pkgs.fetchurl`, change the file's first line from `{config, ...}:` to `{config, pkgs, ...}:`.

4. Change `networking.hostName` if `edgenode` is not what you want to call the machine.
   The flake names its configuration `edgenode` too, so use that name in step 5, or rename it in `flake.nix`.

To run the 0.6 line of Holochain instead of the default 0.7, add one option inside `services.holochain.edgenode`:

```nix
line = "0.6";
```

## 5. Check and switch

```bash
nix flake check --no-build
```

The first `nix flake check` resolves the inputs and writes `flake.lock`.
The lock pins the exact revisions of nixpkgs, the modules and Holochain, so keeping it is what makes the next rebuild the same system.

The directory is deliberately not a git repository.
Nix then treats it as a plain path flake and reads every file in it, so git's ownership checks on a directory owned by your user do not come into play when `sudo` runs the switch.
If you want the configuration under git later, keep it in a separate directory and copy the files in.

The first switch needs the binary cache on the command line.
The cache in `binaryCache.enable` only reaches `nix.conf` once a switch has activated it, and the `nixConfig` the module repository declares does not reach a flake that imports it.
Without the cache, this switch compiles Holochain from source, which takes hours:

```bash
sudo nixos-rebuild switch --flake .#edgenode --option extra-substituters https://holochain-ci.cachix.org --option extra-trusted-public-keys holochain-ci.cachix.org-1:5IUSkZc0aoRS53rfkvH9Kid40NpyjwCMCzwRTXy+QN8=
```

Every later switch is the plain `sudo nixos-rebuild switch --flake .#edgenode`.
If a switch leaves the machine in a state you did not want, `sudo nixos-rebuild switch --rollback` returns to the previous generation, and the boot menu lists earlier generations to boot into.

## 6. See it running

The conductor takes a minute or more to report ready on first boot.
Installing a hApp takes longer, because its wasm is compiled then.

```bash
systemctl status holochain-conductor.service
hc client call --port 4444 list-apps
```

On a node with no hApp configured, `list-apps` prints `[]`.
On a node on the 0.6 line, the same check is `hc sandbox call --running 4444 list-apps`.
With a hApp, `systemctl status holochain-happ-installer.service` and `journalctl -u holochain-happ-installer` show the install.

[First boot sequence](deployment.md#first-boot-sequence) explains what runs in which order, and [Verifying the deployment](deployment.md#verifying-the-deployment) lists the rest of the checks.

To use `sudo` as `operator` over SSH, give the account a password on the console first:

```bash
sudo passwd operator
```

## Where to go next

- **Several machines.** `nix flake init -t github:Sensorica/nixos-holochain/v0.1.0-rc.1#fleet` gives five nodes, Grafana on the first, a Colmena hive and a live ISO.
  On NixOS 26.11, Grafana at this tag downloads its Prometheus data source at start, so the dashboards need internet on that first start; `main` installs it from the Nix store.
  Its README walks through deploying it, and [Fleet (Colmena)](deployment.md#fleet-colmena) has the commands.
  [Two community nodes](examples/community-node.md) is a smaller worked example.
- **Observability.**
  Set `services.holochain.edgenode.nodeExporter.enable` and `services.holochain.edgenode.conductorMetrics.enable` to export host metrics and the conductor's own `holochain_*` series.
  The `services.holochain.fleet.grafana` module draws them on provisioned dashboards, and it needs `adminPasswordFile`, a root-owned file outside the Nix store holding Grafana's administrator password.
  To see the dashboards before you deploy anything, follow [Seeing the dashboards before deploying a fleet](deployment.md#seeing-the-dashboards-before-deploying-a-fleet).
- **Remote access.** `services.holochain.fleet.remoteAccess` joins a machine to your Headscale, and it needs `loginServer`.
  See [Admin plane](admin-plane.md).
- **Moss.** `services.holochain.moss.nodes.<name>` runs a Moss group's always-online node, and one machine can run several.
  See [Moss always-online node](moss-node.md).
- **Every option.**
  [Module options](module-options.md) is the full reference, generated from the module declarations.
  [Architecture](architecture.md) explains how the pieces fit.
