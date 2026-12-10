# The HTTP gateway

A browser cannot speak the conductor's app websocket protocol, so reading a hApp from a web page means something in front of the conductor that turns an HTTP request into a zome call.
That something is `hc-http-gw`, the Holochain Foundation's own gateway, and `modules/holochain/holochain-http-gateway.nix` runs it.

The route is one GET per zome function:

```
GET /{dna-hash}/{installed-app-id}/{zome}/{fn}?payload=<base64url of a JSON document>
```

The gateway decodes the payload, transcodes it to msgpack, dispatches the call over an app websocket it opens through the admin API, and transcodes the reply back to JSON.
`200` carries the zome's answer, `403` means the app or the function is not on the allow list, `404` means no installed app matches the DNA hash and app id.

## Not the bundled `hc http-gw`

Holonix's `hc` ships an `http-gw` subcommand, and the first design (ADR-009) used it.
It was replaced because the bundled build carries whatever gateway version that `hc` was cut with: 0.3.1 in the pinned holonix, on a `hc` from the 0.7 line, while upstream publishes one gateway release per Holochain line and the two are not compatible:

| Holochain | Gateway | Pinned here |
|---|---|---|
| 0.6.x | 0.3.x | `v0.3.5` (holochain_client 0.8.3, holochain_types 0.6.3) |
| 0.7.x | 0.4.x | `v0.4.2` (holochain_client 0.9.1 or later, holochain_types 0.7.2) |

`packages/holochain-http-gateway.nix` builds the tagged source with `rustPlatform.buildRustPackage` and picks the release from the Holochain line, exactly as the network section does.
Both are exposed as `packages.<system>.holochain-http-gateway` and `holochain-http-gateway-0_6`, so an operator can check which binary a node would run without evaluating a system.

The build uses the nixpkgs the matching holonix already pins rather than this flake's own nixpkgs, so the gateway shares the conductor's toolchain; this started because the crate's `rust-toolchain.toml` asked for a rustc newer than nixos-25.05 carried.
That adds no input to the lock.

## Nothing is exposed by default

`allowedAppIds` defaults to `[]`, which means the gateway starts, answers `/health`, and refuses every zome-call path.
Exposing a function is two facts written down:

```nix
services.holochain.gateway = {
  enable = true;
  allowedAppIds = ["dino-adventure"];
  allowedFns.dino-adventure = ["dino_adventure/get_all_dinos_local"];
};
```

The gateway does nothing to tell a read from a write.
`allowedFns.<app> = ["*"]` is accepted, because upstream accepts it, and raises an evaluation warning, because it publishes the app's write functions to anything that can reach the port.

## The first call after boot is slow

The conductor compiles a hApp's wasm on its first zome call, and on a cold node that took 54 to 61 s in the VM tests.
`zomeCallTimeoutMs` defaults to 10000, so a reader who curls the gateway right after boot may see one 500 before the cell is warm; the second call answers in milliseconds.
Wait for `holochain-happ-installer.service` to finish and call once before pointing a demo at it.

## Two implementation details worth knowing

The binary reads its configuration from the environment, and one of those variables carries the app id in its *name*: `HC_GW_ALLOWED_FNS_<app-id>`. systemd rejects an `Environment=` assignment whose name contains a dash, and app ids routinely contain dashes, so the module passes those through `env` in a small launch script and keeps the fixed-name variables in the unit's environment where `systemctl show` can print them.

`hc-http-gw --help` does not work without `HC_GW_ADMIN_WS_URL` set: the program loads its configuration before clap prints anything, and exits with `HC_GW_ADMIN_WS_URL is not set`.
The full variable list is in each option's description in [`module-options.md`](module-options.md).

## The test

`vmTestGateway` installs Dino Adventure v0.3.1 on a real conductor, allows exactly one function, and drives the gateway over HTTP.
`get_all_dinos_local` is a pure read taking no payload; `get_all_dinos` is its sibling in the same zome, equally a read, and deliberately left off the allow list.
The 200 proves the whole path from HTTP to the zome and back; the 403 on a function that exists proves the allow list is what refuses it, not a missing route.
