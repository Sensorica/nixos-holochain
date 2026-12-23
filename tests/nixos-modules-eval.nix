# Evaluate each export on its own, first with its defaults, then enabled.
# Importing the edgenode alongside every module used to hide missing imports.
{
  nixpkgs,
  pkgs,
  self,
  system,
  ...
}: let
  inherit (pkgs) lib;

  host = name: settings:
    (nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        self.nixosModules.${name}
        {
          fileSystems."/" = {
            device = "none";
            fsType = "ext4";
          };
          boot.loader.grub.enable = false;
          system.stateVersion = "26.05";
          services.holochain = settings;
        }
      ];
    }).config;

  # Set companion options through the export under test. The gateway drives
  # a local conductor, while a Moss node can run without its readings.
  enabled = {
    default.edgenode.enable = true;
    holochain-edgenode.edgenode.enable = true;
    holochain-http-gateway = {
      gateway.enable = true;
      edgenode.enable = true;
    };
    holochain-bootstrap.bootstrap.enable = true;
    holochain-windtunnel.windtunnel.enable = true;
    holochain-grafana.fleet.grafana = {
      enable = true;
      adminPasswordFile = "/var/lib/secrets/grafana-admin-password";
    };
    admin-plane.fleet.adminPlane = {
      enable = true;
      headscale.domain = "hs.example.org";
    };
    remote-access.fleet.remoteAccess = {
      enable = true;
      loginServer = "https://hs.example.org";
    };
    # wdocker is packaged only on x86_64. The dashboard also runs on ARM.
    holochain-moss-node =
      if system == "x86_64-linux"
      then {moss.nodes.example = mossNode // {metrics.enable = false;};}
      else {moss.dashboard.enable = true;};
  };
  mossNode.passwordFile = "/var/lib/secrets/moss-node-password";

  # Without the companion service, the module must explain what to enable.
  needsEdgenode = name: settings: let
    cfg = host name settings;
  in
    lib.any (a: !a.assertion && lib.hasInfix "holochain-edgenode" a.message) cfg.assertions
    && !(builtins.tryEval cfg.system.build.toplevel.drvPath).success;

  names = builtins.attrNames self.nixosModules;
  # Force the derivations without adding the systems to the check's build inputs.
  evaluate = name: let
    toplevel = settings: (host name settings).system.build.toplevel.drvPath;
  in
    builtins.deepSeq [(toplevel {}) (toplevel enabled.${name})] name;
in
  assert lib.assertMsg (names == builtins.attrNames enabled) "provide an enabled configuration for each nixosModule";
  assert lib.assertMsg (needsEdgenode "holochain-http-gateway" {gateway.enable = true;}) "the gateway must require a local edgenode";
  assert lib.assertMsg (system == "x86_64-linux" -> needsEdgenode "holochain-moss-node" {moss.nodes.example = mossNode;}) "Moss readings must require the edgenode exporter";
    pkgs.runCommand "nixos-modules-eval" {} ''
      printf '%s\n' ${lib.escapeShellArgs (map evaluate names)} > $out
    ''
