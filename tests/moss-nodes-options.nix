# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix, on x86_64-linux only (wdocker is packaged there alone).
# Moss instances (I3, AD7, #91) and the migration of the single node (N14,
# #90), evaluated without building anything:
#   - two instances on two Moss lines get their own unit, user, data
#     directory, helper, readings file and conductor label, each from its line;
#   - the instance named moss-node keeps the single node's user, data
#     directory, helper, readings file and label, and only its units take the
#     new names;
#   - the old options are aliases: a host written with them evaluates to the
#     very same system as one written with the instance, the old options read
#     the instance's values, and a host that never enables the old node reads
#     `enable = false` and gets no instance;
#   - per-instance refusals (two lines, a bad instance name) name the instance.
# Each refusal is a falsifier: the host must fail, and say which instance.
{
  edgenodeNode,
  inputs,
  pkgs,
  self,
  system,
  ...
}: let
  inherit (pkgs) lib;
  p = self.packages.${system};
  same = a: b: toString a == toString b;
  # A substring test on strings that may carry store paths.
  has = a: b: lib.hasInfix (builtins.unsafeDiscardStringContext a) (builtins.unsafeDiscardStringContext b);

  host = modules:
    (inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      modules =
        [
          {
            fileSystems."/" = {
              device = "none";
              fsType = "ext4";
            };
            boot.loader.grub.enable = false;
            system.stateVersion = "26.05";
            networking.hostName = "moss";
          }
          edgenodeNode
          self.nixosModules.holochain-moss-node
          {
            services.holochain-edgenode = {
              enable = true;
              metricsExporter.enable = true;
            };
          }
        ]
        ++ modules;
    })
    .config;
  failed = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
  refused = cfg: !(builtins.tryEval cfg.system.build.toplevel.drvPath).success;
  says = text: cfg: lib.any (has text) (failed cfg);

  svc = cfg: unit: cfg.systemd.services.${unit}.serviceConfig;
  textfiles = "/var/lib/prometheus-node-exporter-text-files";
  metricsScript = cfg: unit: cfg.systemd.services.${unit}.script;

  two = host [
    {
      services.holochain.moss.nodes = {
        commons = {
          passwordFile = "/var/lib/secrets/moss-commons-password";
          group = "Commons";
        };
        pilot = {
          line = "moss-0.16";
          passwordFile = "/var/lib/secrets/moss-pilot-password";
          inviteFile = "/var/lib/secrets/moss-pilot-invite";
          metrics.enable = false;
        };
      };
    }
  ];

  # Today's single node, written with the old options.
  oldNode = {
    enable = true;
    name = "lab";
    passwordFile = "/var/lib/secrets/moss-node-password";
    group = "Commons";
    appletNames."applet#x" = "General chat";
  };
  viaAliases = host [
    {
      services.holochain-moss-node =
        oldNode
        // {
          dashboard = {
            enable = true;
            title = "Commons";
          };
        };
    }
  ];
  viaInstance = host [
    {
      services.holochain.moss.nodes.moss-node = removeAttrs oldNode ["enable"];
      services.holochain.moss.dashboard = {
        enable = true;
        title = "Commons";
      };
    }
  ];

  cases = {
    "two instances on two lines each take the wdocker of their line" =
      same two.services.holochain.moss.nodes.commons.package p.wdocker-0_15
      && same two.services.holochain.moss.nodes.pilot.package p.wdocker-0_16
      && failed two == [];

    "each instance has its own unit, user and data directory" =
      (svc two "holochain-moss-commons").User
      == "holochain-moss-commons"
      && (svc two "holochain-moss-commons").StateDirectory == "holochain-moss-commons"
      && (svc two "holochain-moss-commons").WorkingDirectory == "/var/lib/holochain-moss-commons"
      && (svc two "holochain-moss-pilot").User == "holochain-moss-pilot"
      && (svc two "holochain-moss-pilot").WorkingDirectory == "/var/lib/holochain-moss-pilot"
      && two.users.users ? holochain-moss-commons
      && two.users.users ? holochain-moss-pilot
      && !(two.users.users ? moss-node)
      && !(two.systemd.services ? moss-node);

    "each instance runs its own line's daemon" =
      has "${p.wdocker-0_15}/bin/wdaemon commons" (svc two "holochain-moss-commons").ExecStart
      && has "${p.wdocker-0_16}/bin/wdaemon pilot" (svc two "holochain-moss-pilot").ExecStart;

    "only the instance with an invite file gets a join unit, and only the one with metrics a readings timer" =
      two.systemd.services ? holochain-moss-pilot-join
      && !(two.systemd.services ? holochain-moss-commons-join)
      && two.systemd.timers ? holochain-moss-commons-metrics
      && !(two.systemd.timers ? holochain-moss-pilot-metrics);

    "an instance's readings carry its own conductor label and file" =
      has "--conductor 'Moss commons'" (metricsScript two "holochain-moss-commons-metrics")
      && has "${textfiles}/holochain-moss-commons.prom" (metricsScript two "holochain-moss-commons-metrics")
      && two.services.holochain-services.units."holochain-moss-commons.service".conductor == "Moss commons"
      && two.services.holochain-services.units."holochain-moss-pilot.service".conductor == "Moss pilot";

    "each instance has its own helper command" = let
      names = map lib.getName two.environment.systemPackages;
    in
      lib.elem "holochain-moss-commons" names && lib.elem "holochain-moss-pilot" names;

    "the moss-node instance keeps the single node's user, data directory, helper, file and label; only its units are renamed" = let
      s = svc viaInstance "holochain-moss-moss-node";
    in
      s.User
      == "moss-node"
      && s.StateDirectory == "moss-node"
      && s.WorkingDirectory == "/var/lib/moss-node"
      && viaInstance.users.users.moss-node.home == "/var/lib/moss-node"
      && (svc viaInstance "holochain-moss-moss-node-metrics").StateDirectory == "moss-node-metrics"
      && has "--conductor Moss " (metricsScript viaInstance "holochain-moss-moss-node-metrics")
      && has "${textfiles}/moss-node.prom" (metricsScript viaInstance "holochain-moss-moss-node-metrics")
      && lib.elem "moss-node" (map lib.getName viaInstance.environment.systemPackages)
      && !(viaInstance.systemd.services ? moss-node);

    "the old options evaluate to the very same system as the moss-node instance" =
      viaAliases.system.build.toplevel.drvPath == viaInstance.system.build.toplevel.drvPath;

    "the old page options provision the same page as the machine-wide ones" = let
      page = c: map (pr: pr.name + " " + toString pr.options.path) c.services.grafana.provision.dashboards.settings.providers;
    in
      page viaAliases != [] && page viaAliases == page viaInstance;

    "the old options read the instance's values" =
      viaAliases.services.holochain-moss-node.name
      == "lab"
      && viaAliases.services.holochain-moss-node.line == "moss-0.15"
      && same viaAliases.services.holochain-moss-node.package p.wdocker-0_15
      && viaAliases.services.holochain-moss-node.metrics.enable
      && viaAliases.services.holochain-moss-node.dashboard.title == "Commons"
      && viaAliases.services.holochain.moss.nodes.moss-node.group == "Commons";

    "a host that never enables the old node reads enable = false and has no instance" = let
      c = host [
        {
          services.holochain-moss-node.passwordFile = "/var/lib/secrets/moss-node-password";
        }
      ];
    in
      !c.services.holochain-moss-node.enable && c.services.holochain.moss.nodes == {} && failed c == [];

    "an instance on line moss-0.15 with the 0.16 wdocker is refused, naming the instance and both lines" = let
      c = host [
        {
          services.holochain.moss.nodes.commons = {
            line = "moss-0.15";
            package = p.wdocker-0_16;
            passwordFile = "/x";
          };
        }
      ];
    in
      says "services.holochain.moss.nodes.commons" c && says ''"moss-0.16"'' c && refused c;

    "an instance name that cannot make a user is refused" = let
      c = host [
        {
          services.holochain.moss.nodes."Bad_Name".passwordFile = "/x";
        }
      ];
    in
      says "services.holochain.moss.nodes.Bad_Name" c && refused c;
  };
  wrong = lib.attrNames (lib.filterAttrs (_: ok: !ok) cases);
in
  assert lib.assertMsg (wrong == []) "tests/moss-nodes-options.nix: ${lib.concatStringsSep "; " wrong}";
    pkgs.runCommand "moss-nodes-options" {} ''
      printf 'ok: %s\n' ${lib.escapeShellArgs (lib.attrNames cases)} > $out
    ''
