# happs/

`.happ` bundles are **not** committed to this repository (ADR-012). Nothing in the flake reads from this directory any more; it exists to document where bundles come from and how to point the module at one.

## Referencing a hApp

Fetch it by hash, so the configuration is reproducible and the bundle stays out of git:

```nix
services.holochain.edgenode.happs = {
  dino-adventure = {
    src = pkgs.fetchurl {
      url = "https://github.com/holochain/dino-adventure/releases/download/v0.3.1/dino-adventure-v0.3.1.happ";
      sha256 = "d7780495ea0405c03eb7550d79d795296b49a64fb1ca55f853b6e567460057a1";
    };
    networkSeed = "workshop-2026";
  };
};
```

The attribute name is the installed app id: it is what `install-app --app-id` is given and what `list-apps` reports back.

To get the hash of a bundle you have not used before:

```bash
nix-prefetch-url --type sha256 <url>   # base32
# or, from a local file
sha256sum <file>
```

## Bundles the VM tests use

Both are published releases, fetched by hash in `nix/shared.nix`:

| Bundle | Line | Used by | sha256 |
|---|---|---|---|
| [Dino Adventure v0.3.1](https://github.com/holochain/dino-adventure/releases/download/v0.3.1/dino-adventure-v0.3.1.happ) | 0.7.1 | `checks.vmTestWithHapp` | `d7780495ea0405c03eb7550d79d795296b49a64fb1ca55f853b6e567460057a1` |
| [Kando v0.17.5](https://github.com/holochain-apps/kando/releases/download/v0.17.5/kando.happ) | 0.6.3 | `checks.vmTestWithHapp-0_6` | `a4cdee64fe32720077e0aade94630f24d0da5e91da33ccbe5bfd894d9d359f28` |

Dino Adventure v0.3.0 was built on hdk 0.7.0 and its `init` writes a capability grant in the 0.7.0 shape, so on a 0.7.2 conductor it installs but its first zome call fails with `missing field `constraint``: Holochain 0.7.1 renamed that field (a breaking change). `vmTestGateway` found it, and v0.3.1, built on hdk 0.7.1, is built for 0.7.1 and later, and it passes `vmTestGateway` on 0.7.2. A 0.7.0 hApp that writes capability grants has to be rebuilt on hdk 0.7.1 before it runs on either.

Neither test is conditional. An earlier version of `vmTestWithHapp` was gated on `builtins.pathExists ./happs/windtunnel.happ`, which meant it silently did not exist: a flake only sees git-tracked files, and `*.happ` is gitignored.

## A fleet's bundles

A fleet fetches its bundles by hash in its own flake, so nothing lands in this directory: `examples/community-node/hosts/common.nix` fetches Dino Adventure that way, and a Moss group's always-online node installs the group's tools itself (`holochain-moss-node`). Wind Tunnel is not a fleet bundle: the `holochain-windtunnel` module lends a machine to the Foundation's test cluster and feeds nothing to Grafana.

Check each project's releases for a bundle built against the Holochain line the fleet runs. As of this writing Wind Tunnel, hREA, Requests & Offers and Nondominium all still publish 0.6.x bundles; only Moss 0.16-dev targets 0.7.
