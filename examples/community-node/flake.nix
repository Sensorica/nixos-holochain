# A community's two Holochain nodes: both run the same hApp on one network
# seed, so they hold one DHT between them, and node-01 also draws the pair on
# Grafana. Copy this directory, rename the hosts, pick your hApps and seed.
#
#   sudo nixos-rebuild switch --flake .#node-01
{
  description = "Two Holochain community nodes built with nixos-holochain";

  inputs = {
    # The module repository's main branch. Pin a release tag instead
    # (github:Sensorica/nixos-holochain/vX.Y.Z) once you deploy for real.
    # A checkout of the module repository evaluates this example against
    # itself with
    #   --override-input nixos-holochain <path-to-checkout>
    # which is what its CI does.
    nixos-holochain.url = "github:Sensorica/nixos-holochain";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    # The edgenode module takes its default conductor and `hc` from
    # `inputs.holonix`; following the module repository keeps both nodes on
    # the Holochain line the modules are tested against (0.7).
    holonix.follows = "nixos-holochain/holonix";
  };

  outputs = inputs @ {
    nixpkgs,
    nixos-holochain,
    ...
  }: let
    mkNode = name:
      nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        # The module reads `inputs.holonix`; specialArgs is how it gets there.
        specialArgs = {inherit inputs;};
        modules = [
          nixos-holochain.nixosModules.holochain-edgenode
          nixos-holochain.nixosModules.holochain-grafana
          ./hosts/${name}/configuration.nix
        ];
      };
  in {
    nixosConfigurations = nixpkgs.lib.genAttrs ["node-01" "node-02"] mkNode;
  };
}
