{
  inputs,
  self,
  ...
}: {
  perSystem = {
    pkgs,
    system,
    shared,
    ...
  }: let
    inherit (shared) bootstrapTest dinoAdventureHapp edgenodeNode fixtureTextfiles happTest holochainRulesFile jqLib kandoHapp metricsChecks metricsTest monitor on06 onX86 restartTest servicesTest smokeTest;
    args = shared;
  in {
    checks = {
      # Every exported nixosModule evaluates in a minimal system
      # (tests/nixos-modules-eval.nix).
      nixosModulesEval = import ../tests/nixos-modules-eval.nix args;
      # The publication guard: no new lab name, LAN address or secret
      # in a tracked file, and an allowlist that only shrinks (tests/public-guard.nix).
      publicGuard = import ../tests/public-guard.nix args;
      # Every exported module lives under modules/{holochain,moss,fleet} and
      # no module path names the lab (tests/layout.nix).
      layout = import ../tests/layout.nix args;
      # The line registry (nix/lines.nix, I2): a line chosen by name gives
      # every package of that line, a host written before the registry
      # evaluates unchanged, and pieces from two lines are refused by an
      # assertion naming both (tests/lines.nix).
      lines = import ../tests/lines.nix args;
      # The one option namespace (AD13, #92): every option path of the
      # modules before the move still evaluates through its alias
      # (modules/renamed-options.nix), every path of the accepted contracts
      # exists, and a host written with the old paths is the same system as
      # with the new ones (tests/option-aliases.nix).
      optionAliases = import ../tests/option-aliases.nix args;
      edgenodeBinaryCache = import ../tests/edgenode-binary-cache.nix args;
      edgenodeConfigRender = import ../tests/edgenode-config-render.nix args;
      # The warning for a /relay relay URL on 0.7.2 and later, and its
      # silences (tests/edgenode-relay-warning.nix).
      edgenodeRelayWarning = import ../tests/edgenode-relay-warning.nix args;
      conductorMetricsJq = import ../tests/conductor-metrics-jq.nix args;
      dhtMetricsJq = import ../tests/dht-metrics-jq.nix args;
      # The whole exporter, run for an edgenode-shaped and a Moss-shaped
      # conductor on captured replies (observability/tests/metrics.nix): the two files
      # declare every shared family with the same bytes and a real
      # node_exporter keeps both, and no name a dashboard shows is a hash.
      inherit (metricsChecks) metricsHelpAgreement metricsNameShape;
      # The provisioned dashboards, with no VM (observability/tests/dashboards.nix): no
      # label but a human one reaches a legend, a display name, a table
      # column or a stat's field, no text shows a variable holding a key,
      # every panel is described and every uid is its own; every stand-in
      # value (1e9, an empty cell) reads as its word in its colour;
      # every timeline shows one word per stretch of a state in Grafana 13; and
      # every Holochain query of every dashboard answers, through the rule
      # file, on the homelab's two conductors plus a clone cell, the node
      # reading its worst conductor, with every series it reads there and
      # every rule it names recorded. Each is also run on broken input and
      # must then fail.
      inherit
        (import ../observability/tests/dashboards.nix {
          inherit pkgs jqLib;
          rules = holochainRulesFile;
          inherit (metricsChecks) runs;
        })
        dashboardLabels
        dashboardWords
        dashboardTimelines
        dashboardQueries
        ;
      # The recording rules every dashboard reads, under promtool's rule
      # tests: a node alone, nodes in step and catching up, contact lost
      # three ways, readings that stop, the homelab's two conductors from
      # the exporter's jq on the captured replies, an app expected and not listed, DHTs
      # with no name, node states, conductors under the default name, a
      # machine in trouble and a healthy one. Each
      # expectation is also broken on its own and must then fail.
      holochainRules = import ../tests/rules.nix {
        inherit pkgs;
        rules = holochainRulesFile;
        overviewRulesFor = units: builtins.head (monitor [{services.holochain.fleet.grafana.overviewUnits = units;}]).services.prometheus.ruleFiles;
        textfiles = fixtureTextfiles;
      };
      # What the grafana module renders, from evaluated systems: node and
      # site labels per scrape target, the refusal of two targets sharing
      # a node name, the rule file with non-default states, and the
      # dashboard rewrite (units, unit names, room constants).
      grafanaProvisioning = import ../tests/provisioning.nix {
        inherit pkgs monitor;
        modules = {
          edgenode = edgenodeNode;
          inherit (self.nixosModules) holochain-http-gateway holochain-bootstrap holochain-windtunnel holochain-moss-node;
        };
      };
      edgenodeNamesWiring = import ../tests/edgenode-names-wiring.nix args;
      vmTestAdminPlane = import ../tests/admin-plane-vm.nix args;
      # What grafana.cookieSecure and duckdns render, evaluated
      # (tests/admin-plane.nix).
      adminPlaneOptions = import ../tests/admin-plane.nix {
        inherit pkgs;
        nixos-holochain = self;
      };
      vmTestGrafana = import ../tests/grafana-vm.nix args;
      vmTestWindtunnel = import ../tests/windtunnel-vm.nix args;
      vmTestGateway = import ../tests/gateway-vm.nix args;
      vmTest = smokeTest {
        name = "holochain-edgenode-smoke";
        line = "0.7";
      };
      vmTest-0_6 = smokeTest {
        name = "holochain-edgenode-smoke-0_6";
        line = "0.6";
        nodeExtra = on06;
      };
      vmTestWithHapp = happTest {
        name = "holochain-edgenode-happ-installer";
        line = "0.7";
        appId = "dino-adventure";
        happ = dinoAdventureHapp;
      };
      # The 0.7 line's gauges are covered end to end by vmTestGrafana; this
      # is the 0.6 half of "both lines produce it".
      vmTestConductorMetrics-0_6 = metricsTest {
        name = "holochain-conductor-metrics-0_6";
        line = "0.6";
        nodeExtra = on06;
      };
      # The 0.7 line's own run, and the exporter's reading of the 0.7
      # dump-network-stats reply.
      vmTestConductorMetrics-0_7 = metricsTest {
        name = "holochain-conductor-metrics-0_7";
        line = "0.7";
      };
      # The conductor's lair keystore opens again after a stop, a restart
      # and a kill (lightningrodlabs/moss#236).
      vmTestConductorRestart = restartTest {name = "holochain-conductor-restart";};
      # Two 0.6 edgenodes find each other through a holochain-bootstrap
      # server with no internet, over its plain-HTTP relay.
      vmTestBootstrap = bootstrapTest {name = "holochain-bootstrap";};
      # The same two-edgenode discovery on the 0.7 line, against the server
      # holonix builds for it (kitsune2 0.5.4), and against the stock
      # 0.7.1 server a Moss 0.16 pilot publishes to: the evidence that a
      # 0.7.2 conductor and a 0.7.1 bootstrap server work together.
      vmTestBootstrap-0_7 = bootstrapTest {
        name = "holochain-bootstrap-0_7";
        line = "0.7";
        relayPath = "";
        serverPackage = self.packages.${system}.bootstrap-srv;
      };
      ${onX86 "vmTestBootstrap-0_7-server-0_7_1"} = bootstrapTest {
        name = "holochain-bootstrap-0_7-server-0_7_1";
        line = "0.7";
        relayPath = "";
        serverPackage = self.packages.${system}.bootstrap-srv-0_7_1;
      };
      # Every service the enabled modules install, on the node page by
      # its name, derived from the configuration: with the bootstrap
      # server and the HTTP gateway, then without the server.
      vmTestServices = servicesTest {name = "holochain-services";};
      vmTestServices-noBootstrap = servicesTest {
        name = "holochain-services-no-bootstrap";
        bootstrap = false;
      };
      vmTestWithHapp-0_6 = happTest {
        name = "holochain-edgenode-happ-installer-0_6";
        line = "0.6";
        appId = "kando";
        happ = kandoHapp;
        nodeExtra = on06;
      };
      ${onX86 "vmTestHoloportInstall"} = import ../tests/holoport-install-vm.nix args;
      # Moss instances (I3, #91), on x86_64 only like wdocker: two instances
      # on two Moss lines get their own unit, user, data directory and label;
      # the instance named moss-node keeps the single node's user and data
      # directory (N14, #90); the old options are aliases that evaluate to the
      # same system as the instance (tests/moss-nodes-options.nix).
      ${onX86 "mossNodesOptions"} = import ../tests/moss-nodes-options.nix args;
      # Two instances on moss-0.15 and moss-0.16 on one machine, each running
      # its own conductor; the 0.16 one joins its own group
      # (tests/moss-nodes-vm.nix).
      ${onX86 "vmTestMossNodes"} = import ../tests/moss-nodes-vm.nix args;
      # Today's single node with a joined group switches to the instance
      # moss-node and is still in its group, keystore and data untouched
      # (tests/moss-migration-vm.nix).
      ${onX86 "vmTestMossMigration"} = import ../tests/moss-migration-vm.nix args;
    };
  };
}
