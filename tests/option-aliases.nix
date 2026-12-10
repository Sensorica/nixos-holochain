# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix.
# The one option namespace (AD13, #92) and its aliases (AD8), evaluated
# without building anything:
#   - every option path the modules declared before the move (6cb8220, the
#     table tests/fixtures/option-renames.txt, old path then new path) still
#     exists, and one that moved is a hidden alias naming its new path;
#   - every path of the accepted interface contracts
#     (tests/fixtures/option-paths-contract.txt) exists and is in the option
#     reference, and no option outside `services.holochain` is;
#   - a host written with the old paths evaluates to the very same system as
#     the same host written with the new ones, and warns where the new host
#     does not.
# A failure names the paths at fault.
{
  inputs,
  pkgs,
  self,
  system,
  ...
}: let
  inherit (pkgs) lib;

  lines = file: lib.filter (l: l != "") (lib.splitString "\n" (builtins.readFile file));
  renames = map (l: let
    w = lib.splitString " " l;
  in {
    old = builtins.elemAt w 0;
    new = builtins.elemAt w 1;
  }) (lines ./fixtures/option-renames.txt);
  contract = lines ./fixtures/option-paths-contract.txt;

  # Every option of every exported module, hidden ones included, as the
  # option reference lists them (a submodule's fields under `<name>`).
  optionsEval = lib.evalModules {
    specialArgs = {
      inherit pkgs inputs;
      modulesPath = "${inputs.nixpkgs}/nixos/modules";
    };
    modules = [{_module.check = false;}] ++ lib.attrValues self.nixosModules;
  };
  declared = lib.listToAttrs (map (o: lib.nameValuePair o.name o) (lib.optionAttrSetToDocList (removeAttrs optionsEval.options ["_module"])));
  # The instance the single Moss node migrated to is `<name>` in the reference.
  docName = lib.replaceStrings [".nodes.moss-node."] [".nodes.<name>."];
  find = path: declared.${docName path} or null;

  # A field of a submodule option (`happs.<name>.src`) moves with its option,
  # so only the option itself carries the alias, and the reference lists no
  # field under a hidden one: an old field exists when its option does.
  isField = path: lib.hasInfix ".<name>." path || lib.hasInfix ".room." path;
  optionOf = path:
    builtins.head (lib.splitString (
        if lib.hasInfix ".<name>." path
        then ".<name>."
        else ".room."
      )
      path)
    + lib.optionalString (!lib.hasInfix ".<name>." path) ".room";
  findOld = path:
    if isField path && find path == null
    then find (optionOf path)
    else find path;
  # The single Moss node's `enable` is a real option, not an alias (N14).
  realOptions = ["services.holochain-moss-node.enable"];
  aliasNames = o: r:
    lib.hasInfix "`${r.new}`" (o.description or "")
    || lib.hasInfix "{option}`${r.new}`" (o.description or "");

  missingOld = map (r: r.old) (lib.filter (r: findOld r.old == null) renames);
  missingNew = map (r: r.new) (lib.filter (r: find r.new == null) renames);
  notAliases = map (r: r.old) (lib.filter (r: let
    o = find r.old;
  in
    r.old
    != r.new
    && o != null
    && !isField r.old
    && !(builtins.elem r.old realOptions)
    && (o.visible || !(aliasNames o r)))
  renames);
  missingContract = lib.filter (p: find p == null) contract;
  # In the reference: visible, and not internal unless the reference lists
  # it anyway (conductorConfigFile, nix/docs.nix).
  hiddenContract = lib.filter (p: let
    o = find p;
  in
    o != null && !(o.visible && (!o.internal || lib.hasSuffix ".conductorConfigFile" p)))
  contract;
  # Nothing in the reference outside the one namespace.
  outside = lib.filter (n: let
    o = declared.${n};
  in
    o.visible && !o.internal && !(lib.hasPrefix "services.holochain." n))
  (lib.attrNames declared);

  # The same host, written twice.
  host = modules:
    (inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      modules =
        [
          self.nixosModules.default
          self.nixosModules.admin-plane
          self.nixosModules.remote-access
          {
            _module.args.inputs = inputs;
            fileSystems."/" = {
              device = "none";
              fsType = "ext4";
            };
            boot.loader.grub.enable = false;
            system.stateVersion = "26.05";
            networking.hostName = "aliases";
            security.acme = {
              acceptTerms = true;
              defaults.email = "ops@example.org";
            };
            systemd.services.watched.script = "true";
          }
        ]
        ++ modules;
    }).config;

  edgenode = {
    enable = true;
    line = "0.7";
    user = "conductor";
    dataDir = "/var/lib/hc";
    passphraseFileName = "pass";
    adminPort = 4445;
    appPort = 8889;
    allowedOrigins = "https://app.example.org";
    adminAllowedOrigins = "holochain_websocket";
    bootstrapUrl = "https://bootstrap.example.org";
    relayUrl = "https://bootstrap.example.org/relay";
    requestTimeoutS = 90;
    dbSyncLevel = "Normal";
    wasmBackend = "wasmi";
    installerTimeout = 120;
    useSystemdNotify = false;
    conductorMetrics = {
      enable = true;
      name = "Conductor";
      interval = "20s";
    };
    binaryCache.enable = false;
    openFirewall = true;
  };
  nodeExporter = {
    enable = true;
    port = 9101;
    textfileDirectory = "/var/lib/textfiles";
  };
  gateway = {
    enable = true;
    address = "0.0.0.0";
    port = 8091;
    allowedAppIds = ["app"];
    allowedFns.app = ["zome/fn"];
    payloadLimitBytes = 2048;
    maxAppConnections = 5;
    zomeCallTimeoutMs = 3000;
    openFirewall = true;
  };
  bootstrap = {
    enable = true;
    quicPort = 7845;
    workerThreads = 2;
    logLevel = "debug";
    extraArgs = ["--sbd-limit-clients" "10"];
    openFirewall = true;
  };
  nginx = {
    enable = true;
    backendPort = 7844;
  };
  windtunnel = {
    enable = true;
    backend = "docker";
    hostname = "runner";
    autoStart = false;
  };
  services = {
    units."watched.service" = "Watched";
    healthChecks."watched.service" = {
      url = "http://127.0.0.1:1/health";
      timeoutSeconds = 3;
    };
  };
  grafana = {
    enable = true;
    grafanaPort = 3001;
    prometheusPort = 9091;
    scrapeTargets.node = {
      address = "node:9101";
      site = "Lab";
    };
    states.staleAfterSeconds = 60;
    scrapeInterval = "20s";
    adminUser = "operator";
    adminPasswordFile = "/var/lib/secrets/grafana";
    overviewUnits."watched.service" = "Watched";
    room = {
      app = "app";
      part = "part";
      label = "App";
    };
    openFirewall = true;
  };
  adminPlane = {
    enable = true;
    acmeEmail = "ops@example.org";
    headscale.domain = "hs.example.org";
    grafana.domain = "grafana.example.org";
    dnsDrift.interval = "1h";
    duckdns.name = "site";
  };
  remoteAccess = {
    enable = true;
    loginServer = "https://hs.example.org";
  };

  oldHost = host [
    {
      services.holochain-edgenode = edgenode // {metricsExporter = nodeExporter;};
      services.holochain-http-gateway = gateway;
      services.holochain-bootstrap = bootstrap // {nginx = nginx // {host = "bootstrap.example.org";};};
      services.holochain-windtunnel = windtunnel;
      services.holochain-services = services;
      services.holochain-grafana = grafana;
      services.admin-plane = adminPlane;
      services.remote-access = remoteAccess;
    }
  ];
  newHost = host [
    {
      services.holochain = {
        edgenode = edgenode // {inherit nodeExporter;};
        inherit gateway windtunnel services;
        bootstrap = bootstrap // {nginx = nginx // {domain = "bootstrap.example.org";};};
        fleet = {inherit grafana adminPlane remoteAccess;};
      };
    }
  ];
  renamedWarnings = cfg: lib.filter (lib.hasInfix "has been renamed") cfg.warnings;
  oldDrv = oldHost.system.build.toplevel.drvPath;
  newDrv = newHost.system.build.toplevel.drvPath;

  # Reading an old path gives what the new one holds, on the host written
  # with the new paths: each moved option of the modules this host imports
  # (not the Moss node's, nor a submodule's fields), read both ways. A value
  # is compared by its JSON (a package by its store path), and the new path
  # must have one: the host sets every option that has no default.
  fingerprint = path: let
    r = builtins.tryEval (builtins.toJSON (lib.getAttrFromPath (lib.splitString "." path) newHost));
  in
    if r.success
    then r.value
    else "<no value>";
  readable = lib.filter (r: r.old != r.new && !isField r.old && !(lib.hasInfix "moss" r.old)) renames;
  misread = map (r: "${r.old} reads ${fingerprint r.old}, ${r.new} holds ${fingerprint r.new}") (lib.filter (r: fingerprint r.old != fingerprint r.new) readable);

  fail = what: paths: lib.optional (paths != []) "${what}:\n  ${lib.concatStringsSep "\n  " paths}";
  failures =
    fail "old option paths that no longer exist" missingOld
    ++ fail "new option paths the rename table names that do not exist" missingNew
    ++ fail "moved option paths that are not hidden aliases of their new path" notAliases
    ++ fail "contract paths that do not exist" missingContract
    ++ fail "contract paths missing from the option reference" hiddenContract
    ++ fail "options in the reference outside services.holochain" outside
    ++ fail "old paths that read another value than their new one" misread
    ++ fail "moved options with no value on a host that sets or defaults them all" (map (r: r.new) (lib.filter (r: fingerprint r.new == "<no value>") readable))
    ++ lib.optional (lib.length readable < 100) "only ${toString (lib.length readable)} moved options were read through their alias"
    ++ lib.optional (oldDrv != newDrv) "a host written with the old paths is another system than the same host with the new ones:\n  ${oldDrv}\n  ${newDrv}"
    ++ lib.optional (renamedWarnings oldHost == []) "a host written with the old paths gets no rename warning"
    ++ lib.optional (renamedWarnings newHost != []) "a host written with the new paths gets rename warnings:\n  ${lib.concatStringsSep "\n  " (renamedWarnings newHost)}";
in
  assert lib.assertMsg (renames != [] && contract != []) "empty fixture";
  assert lib.assertMsg (failures == []) (lib.concatStringsSep "\n" failures);
    pkgs.runCommand "option-aliases" {} ''
      echo "${toString (builtins.length renames)} old paths, ${toString (builtins.length contract)} contract paths, one system" > $out
    ''
