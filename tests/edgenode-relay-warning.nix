# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix.
# The warning for a relay URL that ends in `/relay` on Holochain 0.7.2 or
# later, whose iroh 1.5 asks for `/relay/ping` (a 404 on the bootstrap
# server). Evaluation only: it fires on 0.7.2 with the `/relay` form, and is
# silent with the root form, on the 0.6 line, below 0.7.2 and with the
# default relay. A failed expectation fails evaluation, so `nix flake check
# --no-build` runs it.
{
  edgenodeNode,
  inputs,
  on06,
  pkgs,
  system,
  ...
}: let
  lib = pkgs.lib;
  holochain = inputs.holonix.packages.${system}.holochain;

  warnings = extra: relayUrl:
    (inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        edgenodeNode
        extra
        {
          services.holochain.edgenode =
            {
              enable = true;
              bootstrapUrl = "http://bootstrap.invalid";
              relayAllowPlainText = true;
            }
            // lib.optionalAttrs (relayUrl != null) {inherit relayUrl;};
        }
      ];
    })
    .config
    .warnings;

  fires = ws: lib.any (lib.hasInfix "relayUrl ends in /relay") ws;

  # The same conductor, claiming the version before 0.7.2.
  on071 = {services.holochain.edgenode.package = holochain // {version = "0.7.1";};};

  cases = {
    "0.7.2 with /relay fires" = fires (warnings {} "http://bootstrap.invalid/relay");
    "0.7.2 with /relay/ fires" = fires (warnings {} "http://bootstrap.invalid/relay/");
    "0.7.2 with the root form is silent" = !fires (warnings {} "http://bootstrap.invalid");
    "0.7.2 with the default relay is silent" = !fires (warnings {} null);
    "0.7.1 with /relay is silent" = !fires (warnings on071 "http://bootstrap.invalid/relay");
    "0.6 with /relay is silent" = !fires (warnings on06 "http://bootstrap.invalid/relay");
  };
  failed = lib.attrNames (lib.filterAttrs (_: ok: !ok) cases);
in
  assert lib.assertMsg (failed == []) "edgenodeRelayWarning: ${lib.concatStringsSep "; " failed}";
    pkgs.runCommand "edgenode-relay-warning" {} ''
      echo ${lib.escapeShellArg (lib.concatStringsSep "\n" (lib.attrNames cases))} > $out
    ''
