# Module options

Generated from the module declarations by `nix build .#options-doc`; do not edit by hand. CI fails when this file differs from a fresh build, so regenerate it in the same commit as any option change:

```bash
cp "$(nix build .#options-doc --print-out-paths)" docs/module-options.md
```

The prose about how the modules fit together lives in [`architecture.md`](architecture.md).

## services\.holochain\.bootstrap\.enable

Whether to enable the Kitsune2 bootstrap and relay server (` kitsune2-bootstrap-srv `)\.

One process serves peer discovery at ` /bootstrap/{space} ` and an iroh
relay at ` /relay ` on the same port\. Point conductors at it with
` services.holochain.edgenode.bootstrapUrl = "http(s)://<host>:<port>" `
and ` relayUrl = "http(s)://<host>:<port>/relay" ` (on Holochain 0\.7\.2
drop the ` /relay `: see the ` relayUrl ` option of the edgenode)\.

The relay is open: it has no authentication by default, so anyone who
can reach the port can relay traffic through it\. Keep it on a LAN or
behind a firewall unless that is what you want\. Its state is ephemeral
and cannot be shared between instances, so run one server per network,
not several behind a load balancer
\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.package



The ` kitsune2-bootstrap-srv ` package; keep it on the line of the
conductors that use it\. The default is the ` bootstrap ` of the line
registry’s “0\.6” line, the holonix main-0\.6 build (kitsune2 0\.4\.1) the
pilot fleet runs\. A 0\.7 network takes ` holochainLines.lines."0.7".bootstrap `,
which is ` nixos-holochain.packages.${system}.bootstrap-srv ` (kitsune2 0\.5\.4)\.



*Type:*
package



*Default:*

```nix
holochainLines.lines."0.6".bootstrap
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.extraArgs



Further ` kitsune2-bootstrap-srv ` flags, appended as given\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



*Example:*

```nix
[
  "--max-entries-per-space"
  "64"
  "--allowed-origins"
  "https://example.org"
]
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.listenAddresses



Addresses the HTTP server binds, each on ` port `\. IPv6 addresses go in
brackets\. The default ` [::] ` is dual-stack on Linux and accepts IPv4
as well; on a host with IPv6 disabled, use ` 0.0.0.0 `\.

Do not list both ` 0.0.0.0 ` and ` [::] `, although that is the server’s
own production default\. On Linux the second bind fails with “address
in use”, and the 0\.4\.1 server does not exit on a failed bind: it logs
nothing, listens on nothing and stays up, so systemd reports the unit
active\. Seen in this repository’s VM test, not guessed\.



*Type:*
list of string



*Default:*

```nix
[
  "[::]"
]
```



*Example:*

```nix
[
  "192.0.2.10"
]
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.logLevel



` RUST_LOG ` filter for the server\. Its built-in default is ` debug `,
which logs every request to the journal\.



*Type:*
string



*Default:*

```nix
"info"
```



*Example:*

```nix
"info,kitsune2_bootstrap_srv=debug"
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.nginx\.enable



Whether to enable nginx in front of the server, on ` nginx.domain `, with a Let’s Encrypt
certificate\. The server then listens on the loopback only, in plain
HTTP, on ` nginx.backendPort `; ` port `, ` listenAddresses ` and the TLS
options are ignored\. nginx forwards ` /relay ` as a WebSocket, which is
how the iroh relay talks\.

Needs ` security.acme.acceptTerms ` and an address in
` security.acme.defaults.email `, and a public DNS name for ` nginx.domain `
that reaches this machine on ports 80 and 443\. The QUIC address
discovery endpoint cannot sit behind a TCP proxy: it stays on
` quicPort `, UDP, directly on this machine, with the server’s
self-signed certificate
\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.nginx\.backendPort



The loopback TCP port the server listens on behind nginx\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
7843
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.nginx\.domain



The public DNS name nginx serves and requests the certificate for\.
Conductors use ` https://<domain> ` as their bootstrap URL and, on
Holochain 0\.7\.2 and later, as their relay URL too, with no path
(the 0\.6 line takes ` https://<domain>/relay `)\.



*Type:*
string



*Example:*

```nix
"bootstrap.example.org"
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.openFirewall



Open ` port ` on TCP and ` quicPort ` on UDP\. Conductors on other machines
cannot reach the server without this or an equivalent firewall rule\.
With ` nginx.enable `, the TCP ports are 80 (the certificate challenge)
and 443 instead\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.port



TCP port for bootstrap and relay, over HTTPS when a certificate is
configured and plain HTTP otherwise\. The unit holds
` CAP_NET_BIND_SERVICE ` so a port below 1024 works without root\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
443
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.quicAddress



Address the QUIC address discovery (QAD) endpoint binds, which lets
iroh clients learn their public address\. On Linux ` [::] ` also accepts
IPv4\.



*Type:*
string



*Default:*

```nix
"[::]"
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.quicPort



UDP port for QUIC address discovery; 7842 is iroh’s default\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
7842
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.tlsCertFile



PEM certificate for HTTPS and for QUIC\. A path as a string, read at
service start through systemd’s ` LoadCredential `, so it never enters
the Nix store and may be readable by root only\. Set it together with
` tlsKeyFile `\.

Without it the server speaks plain HTTP, and QUIC uses a self-signed
certificate it generates at start\. That is enough for a LAN of
edgenodes, which then need
` services.holochain.edgenode.relayAllowPlainText = true `\. It is not
enough for a packaged Moss desktop: Moss enables plain-text relays only
in development builds, so a laptop running stock Moss needs this server
on HTTPS with a certificate it trusts\.

The certificate is read once, at start: restart the unit after a
renewal\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"/var/lib/acme/bootstrap.example.org/fullchain.pem"
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.tlsKeyFile



PEM private key matching ` tlsCertFile `, loaded the same way\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"/var/lib/acme/bootstrap.example.org/key.pem"
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.bootstrap\.workerThreads



Worker threads for the HTTP server\. ` null ` keeps the server’s
production default, four per CPU\. The workers block on file IO, which
is why the default exceeds the core count\.



*Type:*
null or (positive integer, meaning >0)



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-bootstrap\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-bootstrap.nix)



## services\.holochain\.edgenode\.enable



Whether to enable Holochain edgenode (conductor + lair + hApp installer)\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.package



Holochain conductor package\. Must belong to ` line `\. Its ` version `
selects the config schema the module renders: below 0\.7 the network
section carries ` bootstrap_url `, ` signal_url ` and ` relay_url `; from 0\.7
it carries ` bootstrap_url ` and ` relay_url `, because ` signal_url ` was
removed from the schema\.



*Type:*
package



*Default:*

```nix
holochainLines.lines.${line}.holochain
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.adminAllowedOrigins



Allowed origins for the admin WebSocket interface\. The default is the
Origin header ` hc ` sends when given no ` --origin `, which is what the
hApp installer and the metrics timer use, and which no browser sends:
with ` * ` any web page open in a browser on the node could drive the
admin API over ` ws://localhost `\. Widen it only for an admin UI you
trust\.



*Type:*
string



*Default:*

```nix
"holochain_websocket"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.adminPort



WebSocket port for the conductor admin interface (bound to localhost)\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
4444
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.allowedOrigins



Allowed origins for the app WebSocket interface the installer attaches:
` * `, a single origin, or a comma-separated list\.



*Type:*
string



*Default:*

```nix
"*"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.appPort



WebSocket port the hApp installer attaches as the app interface\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
8888
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.binaryCache\.enable



Declare the Holochain Foundation’s binary cache
(` https://holochain-ci.cachix.org `) in the host’s ` nix.settings `, so
` holochain ` and ` hc ` are downloaded prebuilt instead of compiled from
source\. A flake’s own ` nixConfig ` does not reach a downstream flake
that imports this module, and without the cache a first
` nixos-rebuild switch ` compiles the whole Holochain workspace
(seen on a homelab rehearsal, 2026-09-26)\.

The setting lands in ` nix.conf ` only once a switch has activated it,
so the very first switch that brings it still builds from source
unless it is run with
` --option extra-substituters https://holochain-ci.cachix.org --option extra-trusted-public-keys <key> `; see docs/deployment\.md\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.bootstrapUrl



Kitsune2 bootstrap server used for WAN peer discovery\. ` null ` selects the
default for the configured line: ` https://dev-test-bootstrap2.holochain.org `
below 0\.7 (Holo-Host/edgenode’s 0\.6\.1 template) and the same URL with a
trailing slash from 0\.7 (what ` holochain --create-config ` writes)\. No
production bootstrap URL is documented for either line, so point this at
your own infrastructure for a real deployment\.



*Type:*
null or string



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.conductorConfigFile



The rendered conductor config, exposed so checks can read it\.



*Type:*
absolute path *(read only)*

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.conductorMetrics\.enable



Whether to enable a timer that exports the conductor’s own network stats as
` holochain_* ` series through node_exporter’s textfile collector\.

This is the fleet dashboard’s Holochain data source\. It calls
` dump-network-stats ` on the admin interface, which answers with
Kitsune2’s ` TransportStats ` on both the 0\.6 and 0\.7 lines, and derives
connection gauges and byte and message counters from it; it also
counts installed apps by status from ` list-apps `\. The counters are
running totals kept in ` conductor-metrics-counters.json ` under
` dataDir `, so a peer disconnecting does not pull them down\. It also
calls ` dump-network-metrics --include-dht-summary ` and writes one
` holochain_dht_* ` series set per DHT the conductor is in (peers, ops
held here and by the best peer, pending fetches, seconds since the
last gossip, completed rounds and timeouts), labelled ` app_id `,
` role ` and ` dna `, and names every app and DHT in ` holochain_app_info `
and ` holochain_dht_info ` from ` displayName ` and ` roleNames `\. Every
line carries ` conductor `, from ` name `\. Requires
` nodeExporter.enable `
\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.conductorMetrics\.interval



How often the timer writes the textfile, as a systemd time span\. The
floor is what the dashboard’s resolution is worth: Prometheus scrapes
node_exporter on its own schedule and simply re-reads whatever the
file last said, so a value far above the scrape interval shows as a
staircase rather than a curve\.



*Type:*
string



*Default:*

```nix
"30s"
```



*Example:*

```nix
"1min"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.conductorMetrics\.name



The ` conductor ` label on every ` holochain_* ` series this node
writes, and the name dashboards show for the conductor\. It keeps
two conductors on one machine apart (this one and a Moss node, say),
so give each its own\.



*Type:*
string



*Default:*

```nix
"Holochain"
```



*Example:*

```nix
"Workshop"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.dataDir



Persistent state directory for the conductor database, the lair keystore
and the generated passphrase\. Created as the unit’s ` StateDirectory ` with
mode 0700\.

Keep it short\. The keystore’s unix socket is ` ${dataDir}/ks/socket ` and
unix socket paths are capped at 108 bytes (` SUN_LEN `); a deeper path makes
the conductor exit at startup with ` path must be shorter than SUN_LEN `\.



*Type:*
absolute path



*Default:*

```nix
"/var/lib/holochain"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.dbSyncLevel



` db_sync_level `, the SQLite synchronous level, from 0\.7 only (0\.6 has
` db_sync_strategy ` instead, which this module does not set)\. ` null `
leaves the conductor default, ` Normal `\. ` Off ` trades crash safety for
speed\. Ignored with a warning below 0\.7\.



*Type:*
null or one of “Full”, “Normal”, “Off”



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.happs



hApps to install and keep enabled, keyed by installed app id\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  dino-adventure = {
    src = pkgs.fetchurl {
      url = "https://github.com/holochain/dino-adventure/releases/download/v0.3.1/dino-adventure-v0.3.1.happ";
      sha256 = "...";
    };
    networkSeed = "workshop-2026";
  };
}

```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.happs\.\<name>\.displayName



What dashboards call this app, as ` app_name ` on the
` holochain_app_info ` and ` holochain_dht_info ` series\. ` null `
falls back to the bundle’s own name from ` list-apps `, with
underscores and dashes read as spaces and the first letter
capitalised (` requests_and_offers ` reads “Requests and
offers”)\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"Requests & Offers"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.happs\.\<name>\.installed



Whether to install this hApp when absent and keep it enabled\.
Setting it to false (or removing the entry) stops managing the
app; it does not disable or uninstall an app already installed\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.happs\.\<name>\.networkSeed



Network seed override for every DNA in this app\.



*Type:*
null or string



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.happs\.\<name>\.roleNames



What dashboards call each part of this app, keyed by DNA role,
as ` part_name ` on ` holochain_dht_info `\. A role left out reads
as nothing when the app has one role, so its network is shown
by the app’s name alone, and otherwise as the role id with a
one-letter prefix dropped and underscores read as spaces
(` rFiles ` reads “Files”)\.



*Type:*
attribute set of string



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  hrea = "Accounting";
  requests_and_offers = "Listings";
}
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.happs\.\<name>\.src



Path to the ` .happ ` bundle\. Fetch it by hash; never commit one (ADR-012)\.



*Type:*
absolute path

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.hcPackage



Holochain CLI package used by the hApp installer\. Must belong to ` line `:
the admin subcommand is ` hc client call ` from 0\.7 and ` hc sandbox call `
below it\.



*Type:*
package



*Default:*

```nix
holochainLines.lines.${line}.hc
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.installerTimeout



Seconds the hApp installer allows each of its waits: the admin interface
answering at all, then, per hApp, the install and the enable settling\.
The conductor needs about 80 seconds to open the port on an
unaccelerated VM, so leave room\. The unit itself has no start timeout,
so raising this is enough\.



*Type:*
signed integer



*Default:*

```nix
300
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.line



The Holochain line (I2) every package of this node comes from: the
conductor, ` hc `, and the HTTP gateway’s default\. ` package ` and
` hcPackage ` stay as overrides; one on another line than this is
refused at evaluation, with both lines named\.



*Type:*
one of “0\.6”, “0\.7”



*Default:*
` "0.7" `, or the line of ` package ` when a host sets ` package ` and no line



*Example:*

```nix
"0.6"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.nodeExporter\.enable



Whether to enable Prometheus node_exporter for fleet observability\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.nodeExporter\.port



Port to expose node metrics on\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
9100
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.nodeExporter\.textfileDirectory



Directory node_exporter’s textfile collector reads\. Every ` *.prom `
file in it is appended to ` /metrics ` verbatim, which is how metrics
that no exporter produces on its own reach Prometheus\.

The directory is created 0755 and owned by ` user `, so the conductor
metrics timer can write into it while node_exporter, which runs as
its own user, can read it\.



*Type:*
absolute path



*Default:*

```nix
"/var/lib/prometheus-node-exporter-text-files"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.openFirewall



Open firewall ports for the app and metrics interfaces\. The admin port
is never opened\. The conductor binds its websockets to localhost, so in
practice this matters for the metrics exporter, and for the app port
only if ` danger_bind_addr ` is configured by hand\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.passphraseFileName



Name of the lair passphrase file inside ` dataDir `\. Generated with mode
0600 on first boot if absent and reused on every boot after that, which
is what lets the keystore open again after a reboot with nobody present\.



*Type:*
string



*Default:*

```nix
"lair-passphrase"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.relayAllowPlainText



Let the iroh transport use a plain-HTTP relay, by rendering
` network.advanced.irohTransport.relayAllowPlainText: true `\. Kitsune2
refuses an ` http:// ` relay URL without it, so the conductor would not
start\. Needed for a LAN ` services.holochain.bootstrap ` server without
TLS; leave it off for an ` https:// ` relay\. Works on both lines\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.relayUrl



Iroh relay used when a direct connection cannot be established\. Required
by the conductor on both lines; ` null ` selects
` https://use1-1.relay.n0.iroh-canary.iroh.link./ `, the default both
0\.6\.3 and 0\.7\.0 write for themselves\.

For a ` services.holochain.bootstrap ` server this is
the same server as ` bootstrapUrl `\. On Holochain 0\.7\.2 and later give it
without a path, ` http(s)://<host>:<port> `: iroh 1\.5 joins ` relay ` and
` ping ` onto this URL and the server answers both at its root, so a URL
ending in ` /relay ` makes the probe ask for ` /relay/ping `, which is a
404, and over plain HTTP the conductor finds no home relay (the module
warns, and ` vmTestBootstrap-0_7-relayPrefix `, a falsifier, shows it)\.
On the 0\.6 line the URL ends in ` /relay `, the form ` vmTestBootstrap `
runs\. A plain ` http:// ` relay also needs ` relayAllowPlainText `\.



*Type:*
null or string



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.requestTimeoutS



` network.request_timeout_s `: seconds before a request and its response
time out\. ` null ` leaves the conductor default, 60\. Same key on both
lines\.



*Type:*
null or (positive integer, meaning >0)



*Default:*

```nix
null
```



*Example:*

```nix
90
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.signalUrl



WebRTC signal server\. Used only below 0\.7, where ` null ` selects
` wss://dev-test-bootstrap2.holochain.org `\. ` network.signal_url ` was
removed from the 0\.7 config schema, so from 0\.7 this option is ignored
and setting it raises a warning; use ` relayUrl ` instead\.



*Type:*
null or string



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.useSystemdNotify



Run the conductor as ` Type = "notify" `, so the unit becomes active only
once the conductor has signalled readiness rather than as soon as the
process exists\. Set to false to fall back to ` Type = "simple" `\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.user



System user the conductor runs as\.



*Type:*
string



*Default:*

```nix
"holochain"
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.edgenode\.wasmBackend



` wasm_backend `, from 0\.7 only: which compiler runs zomes when the
Holochain binary was built with more than one\. The conductor refuses a
backend it was not built with\. ` null ` uses whichever is available\.
Ignored with a warning below 0\.7\.



*Type:*
null or one of “cranelift”, “LLVM”, “wasmi”



*Default:*

```nix
null
```

*Declared by:*
 - [modules/holochain/holochain-edgenode\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-edgenode.nix)



## services\.holochain\.fleet\.adminPlane\.enable



Whether to enable the fleet’s admin plane: Headscale (and optionally Grafana) on public names behind nginx with ACME\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.acmeEmail



Contact address registered with Let’s Encrypt for the account;
` null ` registers without one\. It lands in the repository with the
host’s configuration, so use a shared operations address rather than
a person’s\. The
certificates are ordered when the configuration is switched, over port
80, so the DNS records and the router’s forwards have to exist before
that switch; an order that fails leaves nginx on a self-signed
placeholder until ` systemctl restart acme-order-renew-<name> ` succeeds\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"ops@example.org"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.dnsDrift\.enable



Check every ` interval ` that the public names still resolve to this
site’s public IPv4, and publish ` admin_plane_dns_matches_public_ip `
through node_exporter’s textfile collector\. Meant for a site whose IP
can change and whose registrar cannot be updated automatically; turn
it off when a dynamic-DNS client keeps the records current\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.dnsDrift\.interval



How often the check runs, as a systemd time span\.



*Type:*
string



*Default:*

```nix
"15min"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.dnsDrift\.ipEchoUrl



URL that answers with the caller’s public IPv4 as plain text\.



*Type:*
string



*Default:*

```nix
"https://api.ipify.org"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.dnsDrift\.resolver



Public resolver asked for the names\. Never this machine’s own resolver: the module pins the Headscale name to 127\.0\.0\.1 locally\.



*Type:*
string



*Default:*

```nix
"1.1.1.1"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.dnsDrift\.textfileDirectory



Directory node_exporter’s textfile collector reads; it must already exist (the edgenode’s metrics exporter and ` services.holochain.fleet.grafana ` create it)\. Pointing it elsewhere writes a file nobody scrapes, and a missing directory fails the check in the journal\.



*Type:*
string



*Default:*
` services.holochain.services.textfileDirectory `, which the edgenode’s metrics exporter and ` services.holochain.fleet.grafana ` set to the directory their node_exporter reads, else ` /var/lib/prometheus-node-exporter-text-files `

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.duckdns\.enable



Whether to enable keeping a Duck DNS name on this site’s public IPv4 with ddclient, for a
site whose address changes\. Point the public names at it with a CNAME
once (` headscale.domain ` → ` <name>.duckdns.org `), and the registrar
never has to change again\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.duckdns\.name



The Duck DNS subdomain, without ` .duckdns.org `\.



*Type:*
string



*Example:*

```nix
"my-site"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.duckdns\.tokenFile



The account’s Duck DNS token, root-only\. A path, so the token never
enters the Nix store\.



*Type:*
string



*Default:*

```nix
"/var/lib/secrets/duckdns-token"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.grafana\.cookieSecure



With ` grafana.domain ` set, mark Grafana’s session cookie ` Secure `\.
A browser then keeps it only over HTTPS (or on ` localhost `), so a
login on the plain ` http://<host>:3000 ` address loops back to the
login page\. Keep ` true ` when the public name is the way in; set
` false ` on a host whose operators also log in over the LAN or the
tailnet by address, accepting a session cookie sent without TLS on
those links (the tailnet’s own WireGuard still encrypts it there)\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.grafana\.domain



When set, Grafana (from ` holochain-grafana `) also answers on this
public name over HTTPS, with secure cookies and its root URL rewritten
to match\. Its login page becomes the only gate, so set
` services.holochain.fleet.grafana.adminPasswordFile ` to a strong password
before enabling this; anonymous access and sign-up stay off\. ` null `
keeps Grafana on the LAN and the tailnet only\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"grafana.example.org"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.headscale\.baseDomain



MagicDNS suffix: inside the tailnet machines answer as
` <hostname>.<baseDomain> `\. Headscale refuses to start when the
public ` domain ` sits under it\.



*Type:*
string



*Default:*

```nix
"tailnet.internal"
```



*Example:*

```nix
"lab.internal"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.headscale\.domain



Public name the Tailscale clients log into
(` tailscale up --login-server https://<domain> `)\. It is baked into
every client’s state: changing it later means re-joining every
machine, so pick a name that can follow the server to another host\.



*Type:*
string



*Example:*

```nix
"hs.example.org"
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.adminPlane\.headscale\.nameservers



Resolvers Headscale hands to the clients for every name outside the tailnet\.



*Type:*
list of string



*Default:*

```nix
[
  "1.1.1.1"
  "9.9.9.9"
]
```

*Declared by:*
 - [modules/fleet/admin-plane\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/admin-plane.nix)



## services\.holochain\.fleet\.grafana\.enable



Whether to enable Prometheus + Grafana observability for Holochain fleet\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.adminPasswordFile



Path on the target machine to a file holding the Grafana administrator
password\. Required whenever the module is enabled: there is no
default password, and no option takes one in clear\. The password
never enters the Nix store: systemd hands the file to Grafana
as a credential (` LoadCredential `), and Grafana reads it through a
` $__file{...} ` reference\.

Because systemd reads it, the file can stay owned by root with mode
0400, and it can be created before Grafana (or its user) exists\.
Create it on the node before the first deploy, for example:

```
sudo install -d -m 0700 /var/lib/secrets
sudo install -m 0400 /dev/null /var/lib/secrets/grafana-admin-password
printf '%s' 'the-password' | sudo tee /var/lib/secrets/grafana-admin-password > /dev/null
```

If the file is missing, grafana\.service fails to start and its journal
names the path\.

The path must survive a reboot, so ` /run ` is the wrong place for it
unless a secrets manager repopulates it at boot\.



*Type:*
null or absolute path not in the Nix store



*Default:*

```nix
null
```



*Example:*

```nix
"/var/lib/secrets/grafana-admin-password"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.adminUser



Grafana administrator account\.



*Type:*
string



*Default:*

```nix
"admin"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.dashboards



Directory of Grafana dashboard JSON files to provision\. Everything in
it is loaded at startup and re-read every 30 seconds\. The module ships
five, each titled with the question it answers and all tagged
` holochain `: ` holochain-home ` (“What is this machine running?”),
Grafana’s home page, with each service’s state and version, each
conductor’s Holochain version and each app’s state; ` holochain-now `
(“Is the Holochain network working?”), the room screen;
` holochain-fleet ` (“Which Holochain node needs attention?”), for
whoever runs the fleet;
` holochain-node ` (“Is this node working, app by app?”), one machine;
and ` holochain-network ` (“Is this app in step on every node?”), one
app network across every machine\. They read the recording rules of
observability/rules\.nix, so they agree on every state\.

For a directory in the Nix store, the module sets Grafana’s home page
(` services.grafana.settings.dashboards.default_home_dashboard_path `,
at default priority, so a definition of your own wins): its
` holochain-home.json ` when it has one, with its ` node ` variable
defaulting to this machine (the name of the scrape target on a
loopback address, or at this machine’s host name or FQDN, else
` networking.hostName `), else its
` holochain-now.json `, otherwise a page that lists the dashboards Grafana
has\.
The choice is made while building, so a directory inside a package is
not built during evaluation\.

A directory in the Nix store (a path in your flake, or a directory
inside a flake input or package such as ` "${inputs.x}/dashboards" `)
has every dashboard’s ` units ` textbox variable set from
` overviewUnits ` on its way in, every field override matched by name
to ` name ` given the units’ names as value mappings, and the
` room_app `, ` room_part ` and ` room_label ` constants set from ` room `
when that is set\. Every threshold step that names a ` states ` option
in its ` fromOption ` key takes that option’s value, and the sentences
that quote a state’s threshold quote the value given, so the colours
and the words agree with the state the rules compute\. A directory
outside the store, or a
store path written as a bare string that carries no Nix string
context, is provisioned as it is\.



*Type:*
absolute path



*Default:*

```nix
../../observability/dashboards
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.grafanaPort



Port Grafana listens on\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
3000
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.openFirewall



Open firewall ports for Grafana, Prometheus, and node_exporter\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.overviewUnits



systemd units to watch on every node on top of the ones each node
lists itself, each with the name a person reads for it\. The keys are
units, the values their names; a unit whose name is null, or an entry
of a plain list of units, is shown by its unit name\.

Every node lists its own services in
` services.holochain.services.units `, filled from the modules enabled
on it (the conductor, the HTTP gateway, the local bootstrap and relay,
the Wind Tunnel runner, Prometheus, Grafana, and the services beside
them), and publishes that list through node_exporter\. This option is
for what a node does not list: a machine that does not run these
modules, or a unit of your own on every machine\. Its default is empty,
so what is watched follows each node’s configuration\.

Each key is a regular expression Prometheus matches against the whole
unit name, suffix included, so ` restic-backups-.* ` works, and its name
is given to every unit it matches\. A unit is watched on each node that
runs it, and a node that does not run it has no row for it, so one set
serves a fleet whose machines run different things\. A unit a node
lists itself keeps the name the node gives it\.

The watched units reach the recording rules (` holochain:service_watched `
and ` holochain:service_state `), which the node page’s “Is each
service on this machine running?”, the fleet page’s “Which services
are not running?” and the room screen’s machine tiles read\. For a dashboard of your own, the
keys are also joined with ` | ` into the default of any ` units ` textbox
variable, and every field override matched by name to ` name ` (the
unit label of ` node_systemd_unit_state `) gets one regex value mapping
per named unit\.

The ` holochain:node_problem ` rule, which the problem lists read, gives
every failed unit on the node a sentence of its own whether it is
watched or not, except device, scope and slice units, which the
node_exporter flags these modules set leave out, naming it by its
watched name or, when it has none, by its unit name\.



*Type:*
(attribute set of (null or string)) or (list of string) convertible to it



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  "caddy.service" = "Web server";
  "restic-backups-.*" = "Backups";
}

```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.prometheusPort



Port Prometheus listens on\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
9090
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.room



The one app part a room screen follows writes in\. Rendered into the
constant variables ` room_app `, ` room_part ` and ` room_label ` of every
provisioned dashboard that declares them; when null, those variables
keep the defaults their dashboard gives them\.

An app installed by hand in Moss is not a good choice: its id changes
with every installation and holds ` $ `, which Grafana reads as a
variable\.



*Type:*
null or (submodule)



*Default:*

```nix
null
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.room\.app



The installed_app_id of an app this module’s fleet installs from Nix\.



*Type:*
string



*Example:*

```nix
"requests-and-offers"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.room\.label



The name the room screen gives that app\.



*Type:*
string



*Example:*

```nix
"Requests & Offers"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.room\.part



The role of the app whose writes the room follows\.



*Type:*
string



*Example:*

```nix
"requests_and_offers"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.scrapeInterval



How often Prometheus scrapes its targets\. Prometheus itself defaults to
one minute, which for a lab fleet of a handful of nodes draws a
fifteen-minute window as about fifteen points, and makes ` rate() ` over
a short range flat or empty\. The conductor metrics timer writes every
30 s by default, so this is deliberately below it\.



*Type:*
string



*Default:*

```nix
"15s"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.scrapeTargets



The node_exporter of every node Prometheus scrapes, and the name each
node goes by on the dashboards\. Prometheus attaches the name to every
series from the target as the ` node ` label, so a node that is down is
still shown by its name\.

As an attribute set, each key is the node’s name, and the value gives
its ` address ` (host:port) and, optionally, its ` site `, which becomes a
` site ` label\. As a list of host:port strings, each node is named after
the host part of its address, except that a loopback address
(127\.0\.0\.1, localhost, ::1) takes this machine’s
` networking.hostName `\. A list entry given by an IP address therefore
goes by that address on every dashboard, and evaluation warns about
it: give such a node a name with the attribute set form\.

No two targets may go by the same name: the dashboards aggregate by
` node `, so two targets named alike would read as one machine\. Two
list entries on one host (two ports of a loopback, say) need the
attribute set form\.



*Type:*
(list of string) or attribute set of (submodule)



*Default:*

```nix
[ ]
```



*Example:*

```nix
{
  lab-1 = { address = "node-01:9100"; site = "Main lab"; };
  lab-2 = { address = "node-02:9100"; site = "Main lab"; };
  homelab.address = "100.64.0.7:9100";
}

```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.scrapeTargets\.\<name>\.address



The node’s node_exporter, as host:port\.



*Type:*
string



*Example:*

```nix
"node-01:9100"
```



## services\.holochain\.fleet\.grafana\.scrapeTargets\.\<name>\.site



Where the node is, shown beside its name\. Left out of its series when null\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"Main lab"
```



## services\.holochain\.fleet\.grafana\.secretKeyFile



Path on the target machine to a file holding Grafana’s
` security.secret_key `, the key it encrypts data source secrets with\.
Since NixOS 26\.05 Grafana has no default key and refuses to evaluate
without one\.

When null, the module generates a random key once, at first boot, in
` ${services.grafana.dataDir}/secret_key ` (mode 0400, owned by
` grafana `) and keeps it across rebuilds, so the key never enters the
Nix store\. Set this only to share one key between machines or to
restore one from a backup; like ` adminPasswordFile `, it is handed over
by systemd and can stay root-owned\.



*Type:*
null or absolute path not in the Nix store



*Default:*

```nix
null
```



*Example:*

```nix
"/var/lib/secrets/grafana-secret-key"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.states\.historyWindow



How far back, as a Prometheus duration, a DHT with no peer is
remembered to have had one\. Within it the DHT reads “Lost contact”;
a DHT that had nobody in all of it, on a DNA no other node of the
fleet runs, reads “No one else yet”, which is normal for a node that
is alone\.



*Type:*
string matching the pattern \[0-9]+(ms|s|m|h|d|w|y)



*Default:*

```nix
"24h"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.states\.inStepShare



The share of its best peer’s data a connected DHT must hold, on
average over ` shareWindow `, to read “In step” rather than “Catching
up”\. A healthy DHT rarely holds everything its best peer does, since
new data is always on its way, so 1 would read a working network as
behind for good; 0\.95 is what the pilot’s Moss node’s DHTs held on
2026-09-27\.



*Type:*
integer or floating point number between 0 and 1 (both inclusive)



*Default:*

```nix
0.95
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.states\.shareWindow



The window, as a Prometheus duration, the held share is averaged
over, so a DHT does not flap between “In step” and “Catching up” at
every write\.



*Type:*
string matching the pattern \[0-9]+(ms|s|m|h|d|w|y)



*Default:*

```nix
"10m"
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.states\.silentAfterSeconds



How long a DHT that knows peers may go without gossiping with any of
them before it reads “Lost contact”\.



*Type:*
positive integer, meaning >0



*Default:*

```nix
600
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.grafana\.states\.staleAfterSeconds



How old a conductor’s readings may get before every DHT of it reads
“No fresh readings” and its conductor state reads stale\. The default
covers the metrics timer’s 30 s interval plus the 15 s scrape, with
margin; raise it with ` conductorMetrics.interval `\.



*Type:*
positive integer, meaning >0



*Default:*

```nix
90
```

*Declared by:*
 - [modules/fleet/holochain-grafana\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/holochain-grafana.nix)



## services\.holochain\.fleet\.remoteAccess\.enable



Whether to enable the Tailscale client, logged into the fleet’s Headscale\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/fleet/remote-access\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/remote-access.nix)



## services\.holochain\.fleet\.remoteAccess\.authKeyFile



A pre-auth key from ` headscale preauthkeys create `, read once at the
first connection\. A path, so the key never enters the Nix store\.



*Type:*
string



*Default:*

```nix
"/var/lib/secrets/headscale-authkey"
```

*Declared by:*
 - [modules/fleet/remote-access\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/remote-access.nix)



## services\.holochain\.fleet\.remoteAccess\.loginServer



Headscale’s public URL, as ` tailscale up --login-server ` takes it\. Required when ` enable ` is set\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"https://hs.example.org"
```

*Declared by:*
 - [modules/fleet/remote-access\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/fleet/remote-access.nix)



## services\.holochain\.gateway\.enable



Whether to enable the Holochain HTTP gateway in front of the local conductor\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.package



The ` hc-http-gw ` package to run, on the conductor’s line\. The default
is built from the tagged upstream source for
` services.holochain.edgenode.line `, so it does not have to be
set by hand when the conductor’s line changes; a gateway of another
line is refused at evaluation\.



*Type:*
package



*Default:*
the ` gateway ` of ` services.holochain.edgenode.line `: 0\.4\.x for Holochain 0\.7, 0\.3\.x for 0\.6

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.address



Address the gateway binds to, passed as ` --address ` (` HC_GW_ADDRESS `)\.
The default keeps it on loopback; set it to ` 0.0.0.0 ` and turn on
` services.holochain.gateway.openFirewall ` to serve a LAN\.



*Type:*
string



*Default:*

```nix
"127.0.0.1"
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.adminPort



Admin websocket port of the conductor the gateway drives\. It becomes
` HC_GW_ADMIN_WS_URL=ws://127.0.0.1:<adminPort> `, which the binary
requires: without it the process exits immediately\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
config.services.holochain.edgenode.adminPort
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.allowedAppIds



Installed app ids the gateway is allowed to reach, joined into
` HC_GW_ALLOWED_APP_IDS `\. Empty, the default, exposes nothing: the
gateway runs and refuses every zome-call path\. Each id listed here
needs a matching entry in
` services.holochain.gateway.allowedFns `\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



*Example:*

```nix
[
  "dino-adventure"
]
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.allowedFns



Per app id, the zome functions the gateway may call, written
` zome_name/fn_name `\. Each entry becomes
` HC_GW_ALLOWED_FNS_<app-id> `, a comma separated list\.

The single-element list ` ["*"] ` allows every function in every zome of
that app, which the binary accepts but which also exposes the app’s
writes, since the gateway does nothing else to tell a read from a
write\. Using it raises an evaluation warning\. ` * ` cannot be mixed with
named functions; the binary would fail to parse the value\.



*Type:*
attribute set of list of string



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  dino-adventure = ["dino_adventure/get_all_dinos_local"];
  my-app = ["*"];
}

```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.maxAppConnections



How many app websocket connections the gateway keeps open at once, one
per allowed app, as ` HC_GW_MAX_APP_CONNECTIONS `\. Older connections are
closed when the limit is reached\.



*Type:*
unsigned integer, meaning >=0



*Default:*

```nix
50
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.openFirewall



Open ` services.holochain.gateway.port ` in the firewall\.
Leave it off unless the gateway is meant to be reachable from other
machines; the conductor’s admin interface is reachable through
anything the gateway is allowed to call\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.payloadLimitBytes



Largest accepted ` payload ` query parameter, in bytes, as
` HC_GW_PAYLOAD_LIMIT_BYTES `\. Measured on the base64 text before it is
decoded, so it is really a cap on the URL length the gateway will
process\. Upstream’s own default is the same 10 KiB\.



*Type:*
unsigned integer, meaning >=0



*Default:*

```nix
10240
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.port



Port the gateway listens on, passed as ` --port ` (` HC_GW_PORT `)\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
8090
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.gateway\.zomeCallTimeoutMs

Deadline for a single zome call, in milliseconds, as
` HC_GW_ZOME_CALL_TIMEOUT_MS `\. A call that outruns it answers 500\.



*Type:*
unsigned integer, meaning >=0



*Default:*

```nix
10000
```

*Declared by:*
 - [modules/holochain/holochain-http-gateway\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-http-gateway.nix)



## services\.holochain\.moss\.dashboard\.enable



Provision the Moss node page in this machine’s Grafana\. It lists every
Moss node the monitor’s Prometheus scrapes under the conductor label
` Moss `, so the monitor node enables it even when it runs no Moss node
itself\. One page per machine, outside the instances\.



*Type:*
boolean



*Default:*

```nix
config.services.grafana.enable
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.dashboard\.title



The page’s title\.



*Type:*
string



*Default:*

```nix
"Is the Moss group always online?"
```



*Example:*

```nix
"Commons group on the Holoports"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes



Moss always-online nodes on this machine, one per group, keyed by
instance name\. Each instance ` <name> ` runs the unit
` holochain-moss-<name>.service ` as the user ` holochain-moss-<name> `,
with its data in ` /var/lib/holochain-moss-<name> `, the helper command
` holochain-moss-<name> `, and readings under the conductor label
` Moss <name> `\.

The instance named ` moss-node ` is the one the single node of
` services.holochain-moss-node ` migrates to, and it keeps that node’s
user ` moss-node `, data directory ` /var/lib/moss-node `, helper
` moss-node ` and conductor label ` Moss `: switching keeps its conductor,
keystore and group, with no data moved\. Only its units are renamed,
to ` holochain-moss-moss-node.service ` and its ` -join ` and ` -metrics `
companions\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



*Example:*

```nix
{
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
}

```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.enable



Run this Moss node, its readings timer and its unit names on the
dashboards\. A declared instance is a wanted one, so the default is
` true `; set ` false ` to keep the declaration and stop the node\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.package



wdocker, with the Holochain binary it runs\. Must belong to ` line `;
one of another Moss line is refused at evaluation, with both lines
named\.



*Type:*
package



*Default:*

```nix
holochainLines.lines.${line}.wdocker
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.appletNames



What the dashboards call each Moss tool, keyed by its
installed_app_id (` applet#... `, as the helper’s ` status ` prints it)\.
A tool left out reads by its kind and a number (Vines 1, Vines 2)\. A
tool named here is also expected: when the conductor does not list
it, it reads “Not running”\.



*Type:*
attribute set of string



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  "applet#uhc\$e\$k..." = "General chat";
}
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.bootstrapUrl



The bootstrap server the node’s conductor uses, in place of Moss’s
production one\. A node and the members it serves must use the same
server or they never find each other\. ` null ` keeps wdocker’s
default\. Needs the 0\.16 line\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"https://bootstrap.example.org"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.group



What the dashboards call the Moss group itself (every ` group# ` app
on the conductor)\. A display name only: it does not choose or join
a group, ` inviteFile ` (or the helper’s ` join `) does\. The name is
given from the exporter’s second run on: its previous file says
which group apps there are\.



*Type:*
string



*Default:*

```nix
"Moss group"
```



*Example:*

```nix
"Commons"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.inviteFile



A root-only file holding a Moss group invite (a link, or the bare
` moss-<version>-... ` code, with no trailing newline)\. This is what
joins a group: when set, a oneshot unit joins the group once the
daemon answers and restarts the daemon so Moss sees it online; a
node that already holds a group does nothing, so the file is read
only on the one start that joins\. The invite carries the group’s
network seed: only the path reaches the Nix store, systemd passes the
file as a credential, and the unit’s output never prints the invite\.
Needs the 0\.16 line, whose wdocker takes the profile name from the
environment; on 0\.15 join with the helper’s ` join `\.

Delete the file after the join if the machine’s disk is not trusted
with the seed; the group stays joined\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"/var/lib/secrets/moss-node-invite"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.line



The Moss line (I2) this node and the group it joins are on\.
` "moss-0.15" ` is Moss 0\.15\.8 with Holochain 0\.6\.1, the default;
` "moss-0.16" ` is Moss 0\.16\.0-rc\.4 with the patched Holochain 0\.7\.1
the Moss pilot runs\. wdocker and the group it joins must be on the
same line: an invite from the other line is refused\. Only the 0\.16
line honours ` bootstrapUrl `, ` relayUrl ` and ` inviteFile `\.



*Type:*
one of “moss-0\.15”, “moss-0\.16”



*Default:*
` "moss-0.15" `, or the line of ` package ` when it is set and ` line ` is not



*Example:*

```nix
"moss-0.16"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.metrics\.enable



Write the node’s readings for node_exporter (a timer every 30 s),
which needs ` services.holochain.edgenode ` with its
` nodeExporter `\. The exporter asks the conductor through the
edgenode’s ` hc `, so the conductor and that ` hc ` must be on one
Holochain line: leave it on for the 0\.15 line beside a 0\.6
edgenode, and turn it off for the 0\.16 line, whose readings were not
checked against any ` hc ` (\#166)\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.name



The wdocker conductor’s name, a local label\.



*Type:*
string



*Default:*
the instance’s name, ` <name> `



*Example:*

```nix
"lab"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.nodeDescription



The description shown for the node in the group when ` inviteFile ` joins it\. ` null ` keeps wdocker’s default\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"Always-online node on node-01"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.partNames



What the dashboards call each part (DNA role) of each kind of Moss
app, keyed by kind: “Group” for the group itself, else the tool’s
bundle name without Moss’s leading “h”\. A role left out reads as its
id with a one-letter prefix dropped\.



*Type:*
attribute set of attribute set of string



*Default:*

```nix
{
  Group = {
    assets = "Asset links";
    foyer = "Foyer";
    group = "Members and tools";
  };
  Vines = {
    rFiles = "Files";
    rVines = "Messages";
  };
}
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.passwordFile



A root-only file holding the conductor password, with no trailing
newline\. Only the path reaches the Nix store; systemd passes the file
to the daemon as a credential and the daemon reads it on stdin\. The
same password is asked for once by the helper’s ` join `\.



*Type:*
string



*Example:*

```nix
"/var/lib/secrets/moss-node-password"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.profileName



The name the node’s profile takes inside the group when ` inviteFile ` joins it\. ` null ` keeps wdocker’s random ` wdocker-xxxx `\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"holoport-01"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.moss\.nodes\.\<name>\.relayUrl



The iroh relay the node’s conductor uses; ` kitsune2-bootstrap-srv `
serves it at ` /relay ` on the bootstrap’s own port\. ` null ` keeps
wdocker’s default\. Needs the 0\.16 line\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"https://bootstrap.example.org/relay"
```

*Declared by:*
 - [modules/moss/nodes\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/moss/nodes.nix)



## services\.holochain\.services\.healthChecks



Health checks, keyed by the unit they check, which should also be in
` units `\. A timer runs every one every 30 seconds and writes
` holochain_service_healthy ` (1 or 0) and
` holochain_service_health_timestamp_seconds ` to
` holochain-service-health.prom ` in ` textfileDirectory `\. A service
whose unit is active reads Not answering on the dashboards when its
check fails, and No fresh readings when the last check is older than
` services.holochain.fleet.grafana.states.staleAfterSeconds `\. The bootstrap
module adds its ` /health ` here\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.healthChecks\.\<name>\.insecure



Accept any TLS certificate\. For a check that reaches a service by
its loopback address while its certificate names the host\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.healthChecks\.\<name>\.timeoutSeconds



How long the check waits for an answer before it reads the service as not answering\.



*Type:*
positive integer, meaning >0



*Default:*

```nix
5
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.healthChecks\.\<name>\.url



A URL that answers with a success status while the service works\.



*Type:*
string



*Example:*

```nix
"http://127.0.0.1:443/health"
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.textfileDirectory



The directory node_exporter’s textfile collector reads on this
machine, where the list of services and the health readings are
written\. Set by ` services.holochain.edgenode ` when its
` nodeExporter ` is on, and by ` services.holochain.fleet.grafana ` on a
monitor; on another machine that runs node_exporter with a textfile
collector of its own (a machine that only runs the bootstrap server,
say), set it to that collector’s directory\. Null writes nothing, and
that machine’s services are then missing from the dashboards\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"/var/lib/prometheus-node-exporter-text-files"
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.units



The systemd units this node runs that the Holochain dashboards watch,
each with the name a person reads for it; a value is that name, or
` { name; conductor; version; holochainVersion; } `, where ` version ` is
the version of the package the unit runs and the last two are for a
unit that runs a conductor\.

Filled from the configuration: every nixos-holochain module that is
enabled adds the units it creates (the conductor, the app installer
when there are apps, the conductor readings timer when
` conductorMetrics ` is on, the HTTP gateway, the local bootstrap and
relay, the Wind Tunnel runner, and on a monitor Prometheus and
Grafana), and, on a machine where any of them is enabled, the
services beside them that are enabled here: node_exporter, sshd,
Tailscale and the Nix daemon’s socket\. Each module also gives the
version of the package it runs the unit from, so the home page can
say what runs, in which version, without asking the machine\. Add a
unit of your own the way any attribute set option merges; override a
name with ` lib.mkForce ` on that one attribute\.

Published as ` holochain_service_info ` through node_exporter’s textfile
collector when ` textfileDirectory ` is set\. The home page’s “Is each
service running, and in which version?” lists each of them with its
state and version, the node page’s “Is each service on this machine
running?” with its state,
the fleet page lists the ones that are not running, and the room
screen’s machine tile reads “A service is down” while one has failed,
keeps failing and restarting, has stopped or does not answer\. A unit
systemd does not run has no row; evaluation warns about a listed unit
this configuration does not define\.
` services.holochain.fleet.grafana.overviewUnits `, on the monitor, adds units
to watch on every node on top of these\.



*Type:*
attribute set of ((submodule) or string convertible to it)



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  "caddy.service" = "Web server";
  "holochain-moss-commons-metrics.timer" = "Moss readings, commons (timer)";
}

```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.units\.\<name>\.conductor



For a unit that runs a Holochain conductor, the ` conductor ` label
its readings carry (` services.holochain.edgenode.conductorMetrics.name `
for an edgenode)\. The service then reads Not answering when the
conductor does not answer its admin interface, and No fresh
readings when its readings are old, although systemd says the
unit is active\. A conductor that no listed unit claims is shown
as a service of its own, “Holochain conductor (\<conductor>)”, as
the edgenode names the unit that runs a conductor under a name
other than the default: a Moss node whose readings carry
` conductor="Moss" ` reads “Holochain conductor (Moss)”\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"Workshop"
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.units\.\<name>\.holochainVersion



For a unit that runs a Holochain conductor, the Holochain version
that conductor is, published as the ` holochain_version ` label\.
It differs from ` version ` when the unit runs another program
that brings its own Holochain, as a Moss node does\.



*Type:*
string



*Default:*

```nix
""
```



*Example:*

```nix
"0.6.1"
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.units\.\<name>\.name



The name a person reads for the unit on the dashboards\.



*Type:*
string



*Example:*

```nix
"Local bootstrap and relay"
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.services\.units\.\<name>\.version



The version of what the unit runs, from the package the module
runs it from, never guessed at runtime; published as the
` version ` label\. Empty when the unit has none worth naming (a
readings timer, a container pulled by digest), which the home
page shows as a dash\.



*Type:*
string



*Default:*

```nix
""
```



*Example:*

```nix
"0.6.3"
```

*Declared by:*
 - [modules/holochain/holochain-services\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-services.nix)



## services\.holochain\.windtunnel\.enable



Donate this machine to the Holochain Foundation’s Wind Tunnel test
network\.

The container runs its own Holochain conductor and reports to the
Foundation’s Nomad cluster at ` nomad-server-01.holochain.org `; the
runner’s own README calls these machines “designed to be for internal
use only” and warns that the image “requires extensive permissions on
the host machine that are effectively root access” and “should only be
run on a dedicated machine”\.

Enabling this donates the machine\. It does not feed the fleet
dashboard: the ` holochain_* ` series come from
` services.holochain.edgenode.conductorMetrics `, and nothing in this
module exposes a Prometheus endpoint\. Off by default, deliberately\.



*Type:*
boolean



*Default:*

```nix
false
```



*Example:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-windtunnel\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-windtunnel.nix)



## services\.holochain\.windtunnel\.autoStart



Start the container at boot\. Set to false to keep the unit generated
but idle, which is what the VM test does: the test sandbox has no
network, so the image cannot be pulled there\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [modules/holochain/holochain-windtunnel\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-windtunnel.nix)



## services\.holochain\.windtunnel\.backend



OCI backend used to run the container\. Podman is the default: it needs
no daemon and the NixOS module wires the unit to it directly\. The
runner’s README documents Docker, and the image is indifferent to
which one starts it\.



*Type:*
one of “podman”, “docker”



*Default:*

```nix
"podman"
```

*Declared by:*
 - [modules/holochain/holochain-windtunnel\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-windtunnel.nix)



## services\.holochain\.windtunnel\.extraOptions



Flags passed to ` podman run ` / ` docker run `\. The default is the set the
runner’s README requires: host networking, privileged, and the host
cgroup namespace, so the Nomad agent inside can schedule and supervise
its own workloads\. Removing any of them stops the runner from working;
they are an option only so that a host with a conflicting device or
network setup can adjust them knowingly\.



*Type:*
list of string



*Default:*

```nix
[
  "--net=host"
  "--privileged"
  "--cgroupns=host"
]
```

*Declared by:*
 - [modules/holochain/holochain-windtunnel\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-windtunnel.nix)



## services\.holochain\.windtunnel\.hostname



Hostname the container reports to the Nomad cluster, passed as
` --hostname `\. The runner’s README asks for a unique, recognisable
` nomad-client-<user> ` style name, since it is how the machine is
identified in the Nomad and Tailscale dashboards\.



*Type:*
string



*Default:*

```nix
"nomad-client-${config.networking.hostName}"
```

*Declared by:*
 - [modules/holochain/holochain-windtunnel\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-windtunnel.nix)



## services\.holochain\.windtunnel\.image



Runner image, pinned by digest\.

` ghcr.io/holochain/wind-tunnel-runner ` publishes only the moving tags
` latest `, ` latest-amd64 ` and ` latest-arm64 `, so a tag pin would silently
change what a fleet runs\. The default is the multi-architecture index
digest that ` latest ` resolved to on 2026-08-28, which keeps ` amd64 ` and
` arm64 ` hosts on the same pin\. Re-pin with

skopeo inspect docker://ghcr\.io/holochain/wind-tunnel-runner:latest



*Type:*
string



*Default:*

```nix
"ghcr.io/holochain/wind-tunnel-runner@sha256:650c91806275681bc1961e0e55e85fa7fbf31bebe0c8665fc0a6af71ac330fa2"
```

*Declared by:*
 - [modules/holochain/holochain-windtunnel\.nix](https://github.com/Sensorica/nixos-holochain/blob/main/modules/holochain/holochain-windtunnel.nix)


