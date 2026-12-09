# Every option path of the modules before v0.1.0, aliased to its place under
# `services.holochain.<part>` (AD13, ADR-0030) for one release (AD8, ADR-0025).
# The aliases go in the release after v0.1.0.
#
# One group per module file, which that file imports, so a host that imports
# one exported module gets the aliases of that module and of no other. A
# group is a module with a `key`, so it is merged once however many files
# bring it (holochain-services.nix, say, is imported by every module).
#
# Each alias is `lib.mkRenamedOptionModule`: a definition at the old path
# reaches the new one with its priority (`mkDefault`, `mkForce`) kept, reading
# the old path gives the new one's value, and evaluation warns with the new
# path. An option holding a submodule (`happs`, `units`, `healthChecks`,
# `scrapeTargets`, `room`) is one alias and carries its fields with it. The
# read-only `conductorConfigFile` is the one exception: its alias only reads.
#
# Two leaves change name as well as prefix: the edgenode's `metricsExporter`
# is `nodeExporter`, since it is node_exporter, and the bootstrap's
# `nginx.host` is `nginx.domain`, the word the admin plane uses for the same
# public name.
#
# The single Moss node of `services.holochain-moss-node` is not here: its
# aliases need `enable` to stay a real option defaulting to false, so they
# live with it in ./moss/holochain-moss-node.nix (N14, #90).
#
# The completeness of this table is a check, `optionAliases`
# (tests/option-aliases.nix): every option path that existed before the move
# still evaluates, and every path of the accepted contracts exists.
{lib, ...}: let
  p = lib.splitString ".";
  # The same leaves under an old and a new prefix.
  rename = from: to: leaves: map (leaf: lib.mkRenamedOptionModule (p "${from}.${leaf}") (p "${to}.${leaf}")) leaves;
  # A leaf whose name changes as well as its prefix.
  moveLeaf = from: to: lib.mkRenamedOptionModule (p from) (p to);
  # A read-only option: `mkRenamedOptionModule` forwards definitions, and its
  # forwarding counts as one more definition of a read-only option, which the
  # module system refuses. Nothing can define a read-only option anyway, so
  # this alias only reads.
  readOnlyAlias = from: to: {config, ...}: {
    options = lib.setAttrByPath (p from) (lib.mkOption {
      visible = false;
      readOnly = true;
      description = "Alias of {option}`${to}`.";
      apply = _: lib.getAttrFromPath (p to) config;
    });
  };
  group = name: imports: {
    key = "nixos-holochain/renamed-options/${name}";
    inherit imports;
  };
in {
  edgenode = group "edgenode" (
    rename "services.holochain-edgenode" "services.holochain.edgenode" [
      "enable"
      "line"
      "package"
      "hcPackage"
      "user"
      "dataDir"
      "passphraseFileName"
      "adminPort"
      "appPort"
      "allowedOrigins"
      "adminAllowedOrigins"
      "bootstrapUrl"
      "signalUrl"
      "relayUrl"
      "relayAllowPlainText"
      "requestTimeoutS"
      "dbSyncLevel"
      "wasmBackend"
      "installerTimeout"
      "useSystemdNotify"
      "happs"
      "conductorMetrics.enable"
      "conductorMetrics.name"
      "conductorMetrics.interval"
      "binaryCache.enable"
      "openFirewall"
    ]
    ++ [
      (readOnlyAlias "services.holochain-edgenode.conductorConfigFile" "services.holochain.edgenode.conductorConfigFile")
      (moveLeaf "services.holochain-edgenode.metricsExporter.enable" "services.holochain.edgenode.nodeExporter.enable")
      (moveLeaf "services.holochain-edgenode.metricsExporter.port" "services.holochain.edgenode.nodeExporter.port")
      (moveLeaf "services.holochain-edgenode.metricsExporter.textfileDirectory" "services.holochain.edgenode.nodeExporter.textfileDirectory")
    ]
  );

  gateway = group "gateway" (rename "services.holochain-http-gateway" "services.holochain.gateway" [
    "enable"
    "package"
    "address"
    "port"
    "adminPort"
    "allowedAppIds"
    "allowedFns"
    "payloadLimitBytes"
    "maxAppConnections"
    "zomeCallTimeoutMs"
    "openFirewall"
  ]);

  bootstrap = group "bootstrap" (
    rename "services.holochain-bootstrap" "services.holochain.bootstrap" [
      "enable"
      "package"
      "listenAddresses"
      "port"
      "quicAddress"
      "quicPort"
      "tlsCertFile"
      "tlsKeyFile"
      "workerThreads"
      "logLevel"
      "extraArgs"
      "openFirewall"
      "nginx.enable"
      "nginx.backendPort"
    ]
    ++ [(moveLeaf "services.holochain-bootstrap.nginx.host" "services.holochain.bootstrap.nginx.domain")]
  );

  windtunnel = group "windtunnel" (rename "services.holochain-windtunnel" "services.holochain.windtunnel" [
    "enable"
    "backend"
    "image"
    "hostname"
    "autoStart"
    "extraOptions"
  ]);

  services = group "services" (rename "services.holochain-services" "services.holochain.services" [
    "units"
    "healthChecks"
    "textfileDirectory"
  ]);

  # `adminPassword` stays where it was removed (#87), in ./fleet/holochain-grafana.nix.
  grafana = group "grafana" (rename "services.holochain-grafana" "services.holochain.fleet.grafana" [
    "enable"
    "grafanaPort"
    "prometheusPort"
    "scrapeTargets"
    "states.staleAfterSeconds"
    "states.silentAfterSeconds"
    "states.inStepShare"
    "states.shareWindow"
    "states.historyWindow"
    "scrapeInterval"
    "adminUser"
    "adminPasswordFile"
    "secretKeyFile"
    "dashboards"
    "overviewUnits"
    "room"
    "openFirewall"
  ]);

  adminPlane = group "adminPlane" (rename "services.admin-plane" "services.holochain.fleet.adminPlane" [
    "enable"
    "acmeEmail"
    "headscale.domain"
    "headscale.baseDomain"
    "headscale.nameservers"
    "grafana.domain"
    "grafana.cookieSecure"
    "duckdns.enable"
    "duckdns.name"
    "duckdns.tokenFile"
    "dnsDrift.enable"
    "dnsDrift.textfileDirectory"
    "dnsDrift.interval"
    "dnsDrift.resolver"
    "dnsDrift.ipEchoUrl"
  ]);

  remoteAccess = group "remoteAccess" (rename "services.remote-access" "services.holochain.fleet.remoteAccess" [
    "enable"
    "loginServer"
    "authKeyFile"
  ]);
}
