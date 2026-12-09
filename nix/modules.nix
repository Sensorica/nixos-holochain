{
  inputs,
  self,
  ...
}: {
  flake = {
    # Reusable modules for downstream consumers; examples/community-node
    # is a fleet of two that uses them.
    nixosModules = let
      # The line registry (nix/lines.nix, I2) as the module argument
      # `holochainLines`, read by every module that takes a package from a
      # line. Its packages come from this flake rather than from the
      # consumer's `inputs`, which need not carry a holonix 0.6 input at
      # all. The `key` keeps one copy when several exported modules bring it
      # into the same system.
      holochainLines = {
        lib,
        pkgs,
        ...
      }: {
        key = "nixos-holochain/holochainLines";
        _module.args.holochainLines = lib.mkDefault (import ./lines.nix {
          inherit self inputs;
          system = pkgs.stdenv.hostPlatform.system;
        });
      };
      withLines = module: {imports = [module holochainLines];};
    in {
      holochain-edgenode = withLines ../modules/holochain/holochain-edgenode.nix;
      holochain-windtunnel = ../modules/holochain/holochain-windtunnel.nix;
      holochain-http-gateway = withLines ../modules/holochain/holochain-http-gateway.nix;
      holochain-grafana = ../modules/fleet/holochain-grafana.nix;
      holochain-bootstrap = withLines ../modules/holochain/holochain-bootstrap.nix;
      default = withLines ../modules/holochain;

      # The fleet's admin plane: Headscale and optionally a public
      # Grafana behind nginx with ACME. Not part of `default`: one machine
      # per fleet runs it, and it opens ports 80 and 443.
      admin-plane = ../modules/fleet/admin-plane.nix;

      # The client half of the admin plane: a Tailscale client logged into
      # the fleet's Headscale (AD6). Not part of `default`: a fleet turns it
      # on where it wants remote access, and names its server once.
      remote-access = ../modules/fleet/remote-access.nix;

      # Moss always-online nodes as services, with their readings and page
      # (#28): `services.holochain.moss.nodes.<name>`, one per group, each on
      # its own Moss line (I3, #91), and the single node's old options as
      # aliases of the instance `moss-node` (N14, #90). Not part of
      # `default`: each node runs a conductor of its own. The wdocker package
      # comes from its Moss line in the registry.
      holochain-moss-node = withLines ../modules/moss/holochain-moss-node.nix;
    };
  };
}
