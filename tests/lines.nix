# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix.
# The line registry (I2, AD4, #89), evaluated without building anything:
# nix/lines.nix holds one record per line naming every package it is made
# of, a host picks a line by name and gets that line's packages, a host
# written before the registry (a package set alone, the 0.6 shape the VM
# tests and downstream 0.6 fleets use) lands on that package's line
# unchanged, and a host that takes pieces from two lines is refused by an
# assertion naming both. The refusals are the falsifiers: each mixed host
# must fail, and fail with both line names in its message.
{
  edgenodeNode,
  inputs,
  pkgs,
  self,
  system,
  ...
}: let
  inherit (pkgs) lib;
  registry = import ../nix/lines.nix {inherit self inputs system;};
  p = self.packages.${system};

  # A store path compared as a string: the same derivation, not merely the
  # same version.
  same = a: b: toString a == toString b;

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
          }
        ]
        ++ modules;
    })
    .config;
  failed = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
  namesBoth = a: b: cfg: lib.any (m: lib.hasInfix ''"${a}"'' m && lib.hasInfix ''"${b}"'' m) (failed cfg);
  refusedAtBuild = cfg: !(builtins.tryEval cfg.system.build.toplevel.drvPath).success;

  edge = extra:
    host [
      edgenodeNode
      self.nixosModules.holochain-http-gateway
      {services.holochain.edgenode.enable = true;}
      extra
    ];
  e = cfg: cfg.services.holochain.edgenode;
  gw = cfg: cfg.services.holochain.gateway;

  moss = extra:
    host [
      edgenodeNode
      self.nixosModules.holochain-moss-node
      {
        services.holochain.moss.nodes.moss-node = {
          passwordFile = "/var/lib/secrets/moss-node-password";
          # The readings need the edgenode's node exporter, which is not
          # what these cases are about.
          metrics.enable = false;
        };
      }
      extra
    ];
  m = cfg: cfg.services.holochain.moss.nodes.moss-node;

  conductorCases = {
    "the registry names the conductor lines 0.6 and 0.7" =
      registry.conductorLines == ["0.6" "0.7"];
    "the registry names the Moss lines moss-0.15 and moss-0.16" =
      registry.mossLines == ["moss-0.15" "moss-0.16"];
    "every conductor line names its holochain, hc, gateway and bootstrap" =
      lib.all (n: lib.all (role: registry.lines.${n}.${role} != null) ["holochain" "hc" "gateway" "bootstrap"]) registry.conductorLines;
    "no line names lair, which runs inside the conductor" =
      lib.all (l: !(l ? lair)) (lib.attrValues registry.lines);

    "a host that names no line is on 0.7, with the packages it had before" = let
      c = edge {};
    in
      (e c).line
      == "0.7"
      && same (e c).package inputs.holonix.packages.${system}.holochain
      && same (e c).hcPackage inputs.holonix.packages.${system}.hc
      && failed c == [];

    "line = \"0.6\" alone selects every package of the 0.6 line" = let
      c = edge {
        services.holochain.edgenode.line = "0.6";
        services.holochain.gateway.enable = true;
      };
    in
      same (e c).package p.holochain-0_6
      && same (e c).hcPackage p.hc-0_6
      && same (gw c).package p.holochain-http-gateway-0_6
      && failed c == [];

    "line = \"0.7\" with the gateway selects the 0.7 gateway" = let
      c = edge {services.holochain.gateway.enable = true;};
    in
      same (gw c).package p.holochain-http-gateway && failed c == [];

    "a host that sets the 0.6 packages and no line evaluates unchanged on 0.6" = let
      c = edge {
        services.holochain.edgenode = {
          package = p.holochain-0_6;
          hcPackage = p.hc-0_6;
        };
      };
    in
      (e c).line == "0.6" && failed c == [];

    "a host that sets only the 0.6 conductor gets the 0.6 hc with it" = let
      c = edge {services.holochain.edgenode.package = p.holochain-0_6;};
    in
      (e c).line == "0.6" && same (e c).hcPackage p.hc-0_6 && failed c == [];

    # The falsifiers: pieces from two lines.
    "line 0.7 with the 0.6 hc is refused, naming both lines" = let
      c = edge {services.holochain.edgenode.hcPackage = p.hc-0_6;};
    in
      namesBoth "0.7" "0.6" c && refusedAtBuild c;

    "the 0.6 conductor with the 0.7 hc is refused, naming both lines" = let
      c = edge {
        services.holochain.edgenode = {
          package = p.holochain-0_6;
          hcPackage = inputs.holonix.packages.${system}.hc;
        };
      };
    in
      namesBoth "0.6" "0.7" c;

    "line 0.6 with the 0.7 conductor is refused, naming both lines" = let
      c = edge {
        services.holochain.edgenode = {
          line = "0.6";
          package = inputs.holonix.packages.${system}.holochain;
        };
      };
    in
      namesBoth "0.6" "0.7" c;

    "a 0.7 node with the 0.6 gateway is refused, naming both lines" = let
      c = edge {
        services.holochain.gateway = {
          enable = true;
          package = p.holochain-http-gateway-0_6;
        };
      };
    in
      namesBoth "0.7" "0.6" c;
  };

  # wdocker is packaged for x86_64-linux only (nix/moss.nix).
  mossCases = lib.optionalAttrs (system == "x86_64-linux") {
    "a Moss node that names no line is on moss-0.15, with the wdocker it had before" = let
      c = moss {};
    in
      (m c).line == "moss-0.15" && same (m c).package p.wdocker-0_15 && failed c == [];

    "line = \"moss-0.16\" selects the 0.16 wdocker" = let
      c = moss {services.holochain.moss.nodes.moss-node.line = "moss-0.16";};
    in
      same (m c).package p.wdocker-0_16 && failed c == [];

    "a Moss node that sets the 0.16 wdocker and no line evaluates unchanged on moss-0.16" = let
      c = moss {services.holochain.moss.nodes.moss-node.package = p.wdocker-0_16;};
    in
      (m c).line == "moss-0.16" && failed c == [];

    "line moss-0.15 with the 0.16 wdocker is refused, naming both lines" = let
      c = moss {
        services.holochain.moss.nodes.moss-node = {
          line = "moss-0.15";
          package = p.wdocker-0_16;
        };
      };
    in
      namesBoth "moss-0.15" "moss-0.16" c && refusedAtBuild c;
  };

  cases = conductorCases // mossCases;
  wrong = lib.attrNames (lib.filterAttrs (_: ok: !ok) cases);
in
  assert lib.assertMsg (wrong == []) "tests/lines.nix: ${lib.concatStringsSep "; " wrong}";
    pkgs.runCommand "lines" {} ''
      printf 'ok: %s\n' ${lib.escapeShellArgs (lib.attrNames cases)} > $out
    ''
