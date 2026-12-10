# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix.
# The admin plane end to end: a client joins the tailnet through
# nginx (the ts2021 upgrade is the part a proxy breaks), the bare
# name answers 403 with the private page, and Grafana answers on its
# own name. Let's Encrypt cannot run in the sandbox, so the test
# swaps ACME for a self-signed certificate the client trusts. The
# drift check gets its internet from a third machine, which answers
# "the public IP" over HTTP and the public names over DNS; the test
# reads node_exporter's /metrics for the result, with the check's
# textfile directory left at its default.
{
  pkgs,
  self,
  ...
}: let
  hsName = "hs.admin-plane.test";
  grafanaName = "grafana.admin-plane.test";
  cert =
    pkgs.runCommand "admin-plane-test-cert" {
      nativeBuildInputs = [pkgs.openssl];
    } ''
      mkdir -p $out
      openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
        -keyout $out/key.pem -out $out/cert.pem \
        -subj "/CN=${hsName}" \
        -addext "subjectAltName=DNS:${hsName},DNS:${grafanaName}"
    '';
  # What the third machine's IP echo says the site's public IPv4 is, and
  # what its DNS says the names resolve to before and after the drift.
  publicIp = "203.0.113.7";
  movedIp = "203.0.113.9";
  dnsHosts = "/var/lib/dns-drift/hosts";
  noAcme = name: {
    enableACME = pkgs.lib.mkForce false;
    sslCertificate = "${cert}/cert.pem";
    sslCertificateKey = "${cert}/key.pem";
  };
in
  pkgs.testers.nixosTest {
    name = "admin-plane";
    nodes.server = {nodes, ...}: {
      imports = [
        self.nixosModules.admin-plane
        self.nixosModules.holochain-grafana
      ];
      services.holochain.fleet.grafana.enable = true;
      services.holochain.fleet.grafana.adminPasswordFile = "/var/lib/secrets/grafana-admin-password";
      services.holochain.fleet.adminPlane = {
        enable = true;
        headscale = {
          domain = hsName;
          baseDomain = "fleet.internal";
        };
        grafana.domain = grafanaName;
      };
      # Headscale fetches Tailscale's DERP map at startup and exits
      # when it cannot; the sandbox has no internet, so the test
      # serves its own relay instead, as nixpkgs' headscale test does.
      services.headscale.settings.derp = {
        server = {
          enabled = true;
          region_id = 999;
          stun_listen_addr = "0.0.0.0:3478";
        };
        urls = pkgs.lib.mkForce [];
      };
      networking.firewall.allowedUDPPorts = [3478];
      services.nginx.virtualHosts.${hsName} = noAcme hsName;
      services.nginx.virtualHosts.${grafanaName} = noAcme grafanaName;
      security.pki.certificateFiles = ["${cert}/cert.pem"];
      environment.systemPackages = [pkgs.curl];
      # The drift check asks the third machine for the public IP and
      # the names, where it would ask the internet. Its textfile
      # directory stays the default, the one Grafana's node_exporter
      # reads.
      services.holochain.fleet.adminPlane.dnsDrift = {
        ipEchoUrl = "http://${nodes.ext.networking.primaryIPAddress}/";
        resolver = nodes.ext.networking.primaryIPAddress;
      };
      # Grafana will not start without its credential file.
      systemd.tmpfiles.rules = [
        "d /var/lib/secrets 0700 root root - -"
        "f /var/lib/secrets/grafana-admin-password 0400 root root - admin-plane-test"
      ];
    };
    # Stands in for the internet: an IP echo on port 80 and a resolver
    # on port 53 that answers from a hosts file the test rewrites.
    nodes.ext = {nodes, ...}: {
      networking.firewall.allowedTCPPorts = [53 80];
      networking.firewall.allowedUDPPorts = [53];
      services.nginx = {
        enable = true;
        virtualHosts."ip-echo" = {
          default = true;
          locations."/".extraConfig = ''
            default_type text/plain;
            return 200 "${publicIp}";
          '';
        };
      };
      services.dnsmasq = {
        enable = true;
        resolveLocalQueries = false;
        settings = {
          no-resolv = true;
          no-hosts = true;
          addn-hosts = dnsHosts;
        };
      };
      systemd.tmpfiles.rules = ["d /var/lib/dns-drift 0755 root root - -"];
    };
    nodes.client = {nodes, ...}: {
      services.tailscale.enable = true;
      security.pki.certificateFiles = ["${cert}/cert.pem"];
      networking.hosts.${nodes.server.networking.primaryIPAddress} = [hsName grafanaName];
      environment.systemPackages = [pkgs.curl];
    };
    testScript = ''
      start_all()
      server.wait_for_unit("headscale.service")
      server.wait_for_unit("nginx.service")
      server.wait_for_unit("grafana.service")
      server.wait_for_open_port(443)

      with subtest("Headscale answers through nginx, the bare name is private"):
          client.wait_until_succeeds("curl -fsS https://${hsName}/health")
          code = client.succeed("curl -s -o /dev/null -w '%{http_code}' https://${hsName}/")
          assert code == "403", f"expected 403 on /, got {code}"
          body = client.succeed("curl -s https://${hsName}/")
          assert "Private server" in body, body

      with subtest("Plain HTTP only redirects"):
          code = client.succeed("curl -s -o /dev/null -w '%{http_code}' http://${hsName}/health")
          assert code == "301", f"expected 301 on port 80, got {code}"

      with subtest("Grafana answers on its public name with its public root URL"):
          client.wait_until_succeeds("curl -fsS https://${grafanaName}/api/health")
          login = client.succeed("curl -s https://${grafanaName}/login")
          assert "https://${grafanaName}/" in login, "root_url not rewritten"

      with subtest("A client joins the tailnet through the proxy"):
          server.succeed("headscale users create fleet")
          uid = server.succeed("headscale users list -o json | ${pkgs.jq}/bin/jq -r '.[0].id'").strip()
          key = server.succeed(f"headscale preauthkeys create --user {uid} --expiration 1h").strip().splitlines()[-1]
          client.wait_for_unit("tailscaled.service")
          client.succeed(f"tailscale up --login-server https://${hsName} --authkey {key} --hostname client")
          server.wait_until_succeeds("headscale nodes list -o json | ${pkgs.jq}/bin/jq -e 'map(select(.name == \"client\")) | length == 1'")
          client.wait_until_succeeds("tailscale ip -4 | grep -E '^100\\.'")

      with subtest("The dashboards list the admin plane, healthy through the certificate"):
          server.succeed("systemctl start holochain-service-health.service")
          health = server.succeed("cat /var/lib/prometheus-node-exporter-text-files/holochain-service-health.prom")
          for unit in ["headscale.service", "nginx.service"]:
              assert f'holochain_service_healthy{{name="{unit}"}} 1' in health, health
          listed = server.succeed("cat /var/lib/prometheus-node-exporter-text-files/holochain-services.prom")
          assert 'service="Remote access (Headscale)"' in listed, listed

      with subtest("The drift check is installed"):
          server.succeed("systemctl cat admin-plane-dns-drift.timer")
          server.succeed("systemctl cat admin-plane-dns-drift.service")

      with subtest("node_exporter reports 1 for each name that resolves to the public IP"):
          drift_names = ["${hsName}", "${grafanaName}"]

          def set_dns(ip):
              ext.succeed(f"echo '{ip} ${hsName} ${grafanaName}' > ${dnsHosts}")
              ext.succeed("systemctl restart dnsmasq.service")
              ext.wait_for_open_port(53)

          def drift_metrics():
              # Only the explicit start below runs the check; the timer
              # would fire two minutes after boot, mid-test.
              server.succeed("systemctl start admin-plane-dns-drift.service")
              return server.succeed("curl -fsS http://localhost:9100/metrics | grep '^admin_plane_dns_matches_public_ip'")

          ext.wait_for_unit("nginx.service")
          ext.wait_for_unit("dnsmasq.service")
          server.succeed("systemctl stop admin-plane-dns-drift.timer")
          server.wait_for_unit("prometheus-node-exporter.service")
          set_dns("${publicIp}")
          metrics = drift_metrics()
          for name in drift_names:
              assert f'admin_plane_dns_matches_public_ip{{name="{name}"}} 1' in metrics, metrics

      with subtest("The next run reads 0 once the DNS answer is another address"):
          set_dns("${movedIp}")
          metrics = drift_metrics()
          for name in drift_names:
              assert f'admin_plane_dns_matches_public_ip{{name="{name}"}} 0' in metrics, metrics
          journal = server.succeed("journalctl -u admin-plane-dns-drift.service --no-pager")
          assert "resolves to '${movedIp}', the public IPv4 is ${publicIp}" in journal, journal
    '';
  }
