# Shared by both nodes: the boot layout, the operator account and the
# Holochain service with the community's hApp. Each host's own file sets its
# hostname and imports its hardware-configuration.nix.
{
  config,
  pkgs,
  ...
}: let
  # Pasted once, used for the operator account and for root below.
  # Public keys are not secrets, and a flake only sees git-tracked files, so
  # they live here. Paste your `ssh-ed25519 ...` line before deploying; with
  # this list empty the nodes have no way in over SSH.
  operatorKeys = [
    # "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA... operator@laptop"
  ];

  # One seed for the whole community: every node that installs the hApp with
  # it joins the same DHT, and stays off the public network the hApp shares
  # with everyone else who installs it without one.
  networkSeed = "my-community-2026";
in {
  # One tree for legacy BIOS and UEFI (ADR-017 in the module repository): GPT
  # with a 1 MiB `bios_grub` partition and an ESP, GRUB installed twice. NixOS
  # writes the EFI half from this block; the `holoport-install` package of the
  # module repository writes the BIOS half and lays out the disk.
  boot.loader.grub = {
    enable = true;
    device = "nodev";
    efiSupport = true;
    efiInstallAsRemovable = true;
  };
  # The ESP is not /boot: the BIOS GRUB keeps its own directory at /boot/grub.
  boot.loader.efi.efiSysMountPoint = "/efi-boot";

  time.timeZone = "UTC";

  services.openssh.enable = true;

  users.users.operator = {
    isNormalUser = true;
    extraGroups = ["wheel"];
    openssh.authorizedKeys.keys = operatorKeys;
  };

  # `operator` has no password, so sudo cannot let it in: root takes the same
  # keys. PermitRootLogin stays at its NixOS default, prohibit-password: keys
  # only.
  users.users.root.openssh.authorizedKeys.keys = operatorKeys;

  # `hc`, matched to the conductor's line, for the admin interface on the
  # node itself: `hc client call --port 4444 list-apps`.
  environment.systemPackages = [config.services.holochain.edgenode.hcPackage];

  services.holochain.edgenode = {
    enable = true;
    # Opens the app port, and node_exporter's port for node-01's Prometheus.
    openFirewall = true;
    nodeExporter.enable = true;
    conductorMetrics.enable = true;

    # Dino Adventure is the Holochain Foundation's own demo app for the 0.7
    # line. Bundles are fetched by hash, never committed; swap in your own
    # hApps here, one attribute per app.
    happs.dino-adventure = {
      src = pkgs.fetchurl {
        url = "https://github.com/holochain/dino-adventure/releases/download/v0.3.0/dino-adventure-v0.3.0.happ";
        sha256 = "4dd11f7c5f5ee73f9472827e48ab3538f53f37f819af610bf8de95c10ee74f72";
      };
      inherit networkSeed;
    };
  };

  system.stateVersion = "26.11";
}
