# node-01 runs the hApp like node-02, and also scrapes both nodes and draws
# them on Grafana at http://node-01:3000.
{...}: {
  imports = [
    ../common.nix
    ./hardware-configuration.nix
  ];

  networking.hostName = "node-01";

  services.holochain.fleet.grafana = {
    enable = true;
    openFirewall = true;
    # Written by hand on the node before the first switch, root-only, never
    # committed: the module has no default password.
    adminPasswordFile = "/var/lib/secrets/grafana-admin-password";
    scrapeTargets = [
      "node-01:9100"
      "node-02:9100"
    ];
  };
}
