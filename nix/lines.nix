# nix/lines.nix: the line registry (I2, AD4). One record per line, naming every package it is made of.
# A host picks a line by name; modules read the record through the `holochainLines` module argument,
# and an evaluation-time assertion refuses a package override that belongs to another line.
#
# Not a module: nix/modules.nix passes this value to every module as the
# argument `holochainLines`, so it declares no option and removes none.
# Lair has no record: it runs inside the conductor (`lair_server_in_proc`)
# and has no package of its own. The Moss packages exist on x86_64-linux
# only (nix/moss.nix); the records are lazy, so another system reads the
# line names without touching them.
{
  self,
  inputs,
  system,
}: let
  p = self.packages.${system};
  holonix = inputs.holonix.packages.${system};
  lines = {
    "0.6" = {
      kind = "conductor";
      holochain = p.holochain-0_6;
      hc = p.hc-0_6;
      gateway = p.holochain-http-gateway-0_6;
      bootstrap = p.bootstrap-srv-0_6;
    };
    "0.7" = {
      kind = "conductor";
      holochain = holonix.holochain;
      hc = holonix.hc;
      gateway = p.holochain-http-gateway;
      bootstrap = p.bootstrap-srv;
    };
    "moss-0.15" = {
      kind = "moss";
      wdocker = p.wdocker-0_15; # Moss 0.15.8, Holochain 0.6.1
      bootstrap = null; # this wdocker reads no bootstrap or relay URL
    };
    "moss-0.16" = {
      kind = "moss";
      wdocker = p.wdocker-0_16; # Moss 0.16.0-rc.4, Holochain 0.7.1-mdns.8
      bootstrap = p.bootstrap-srv-0_7_1;
    };
  };
  namesOf = kind: builtins.attrNames (inputs.nixpkgs.lib.filterAttrs (_: l: l.kind == kind) lines);
in {
  inherit lines;
  conductorLines = namesOf "conductor"; # the enum of services.holochain.edgenode.line
  mossLines = namesOf "moss"; # the enum of services.holochain.moss.nodes.<name>.line
}
