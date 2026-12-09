# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix, on x86_64-linux only.
# Two Moss instances on two Moss lines on one machine (I3, AD7, #91):
# `commons` on moss-0.15 and `pilot` on moss-0.16, each its own unit, user,
# data directory and conductor, running its own line's Holochain.
#
# Each reaches the state its line can reach with no network, the standard of
# the single-node tests: the 0.15 instance reaches "Daemon ready." and writes
# its readings under its own conductor label (its join stays at a terminal,
# vmTestMossNode); the 0.16 instance joins its own group from its invite file
# (an unstewarded group made up for the test, as vmTestPilotNode does) and is
# restarted once after the join. Restarting one instance leaves the other
# running, and neither touches the other's files.
{
  inputs,
  pkgs,
  self,
  system,
  ...
}: let
  group = import ./fixtures/moss-group-0_16.nix {inherit pkgs;};
  p = self.packages.${system};
  seed = "instances-vm-test-seed-5b1e";
  commonsRoot = "/var/lib/holochain-moss-commons/.local/share/wdocker/0.15.x";
  pilotRoot = group.root "/var/lib/holochain-moss-pilot";
  pilotWdocker = "runuser -u holochain-moss-pilot -- env HOME=/var/lib/holochain-moss-pilot WDOCKER_PASSWORD=pilot-pw ${p.wdocker-0_16}/bin/wdocker";
in
  pkgs.testers.nixosTest {
    name = "moss-nodes";
    nodes.machine = {
      imports = [
        self.nixosModules.holochain-edgenode
        self.nixosModules.holochain-moss-node
      ];
      virtualisation = {
        cores = 4;
        memorySize = 5120;
        diskSize = 12288;
      };
      # The 0.15 instance's readings go through the edgenode's exporter, whose
      # hc must be on the same Holochain line as that conductor (0.6).
      services.holochain-edgenode = {
        enable = true;
        package = inputs.holonix-0_6.packages.${system}.holochain;
        hcPackage = inputs.holonix-0_6.packages.${system}.hc;
        metricsExporter.enable = true;
      };
      services.holochain.moss.nodes = {
        commons = {
          passwordFile = "/etc/moss-commons-password";
          group = "Commons";
        };
        pilot = {
          line = "moss-0.16";
          passwordFile = "/etc/moss-pilot-password";
          inviteFile = "/etc/moss-pilot-invite";
          profileName = "vm-pilot-node";
          nodeDescription = "VM test node";
          metrics.enable = false;
        };
      };
      environment.etc = {
        "moss-commons-password" = {
          text = "commons-pw";
          mode = "0400";
        };
        "moss-pilot-password" = {
          text = "pilot-pw";
          mode = "0400";
        };
        "moss-pilot-invite" = {
          text = group.invite seed;
          mode = "0400";
        };
      };
      systemd.tmpfiles.rules = group.tmpfiles {
        user = "holochain-moss-pilot";
        home = "/var/lib/holochain-moss-pilot";
        conductor = "pilot";
      };
    };

    testScript = ''
      def ready_count(unit):
          return int(machine.succeed(f"journalctl -u {unit} --no-pager | grep -c 'Daemon ready.' || true").strip())

      for unit in ("holochain-moss-commons", "holochain-moss-pilot"):
          machine.wait_for_unit(f"{unit}.service")
          machine.wait_until_succeeds(
              f"journalctl -u {unit} --no-pager | grep -q 'Daemon ready.'", timeout=300)

      # Its own unit, user and data directory each, and nothing of the single node.
      for name in ("commons", "pilot"):
          unit = f"holochain-moss-{name}"
          user = machine.succeed(f"systemctl show {unit} -p User --value").strip()
          assert user == unit, (unit, user)
          workdir = machine.succeed(f"systemctl show {unit} -p WorkingDirectory --value").strip()
          assert workdir == f"/var/lib/{unit}", (unit, workdir)
          owner = machine.succeed(f"stat -c '%U %a' /var/lib/{unit}").strip()
          assert owner == f"{unit} 700", (unit, owner)
          machine.succeed(f"{unit} --help | grep -q 'join \"INVITE_LINK\"'")
      machine.fail("id moss-node")
      machine.fail("systemctl cat moss-node.service")

      # Each conductor lives under its own instance, on its own line's data root.
      machine.succeed("test -d ${commonsRoot}/conductors/commons")
      machine.succeed("test -d ${pilotRoot}/conductors/pilot")
      machine.fail("test -e /var/lib/holochain-moss-commons/.local/share/wdocker/0.16.0-rc")
      machine.fail("test -e /var/lib/holochain-moss-pilot/.local/share/wdocker/0.15.x")

      # Each runs its own line's Holochain, as its own user.
      for user, binary in (
          ("holochain-moss-commons", "${p.wdocker-0_15}/libexec/wdocker/holochain-v0.6.1-moss-0.15-wdocker"),
          ("holochain-moss-pilot", "${p.wdocker-0_16}/libexec/wdocker/holochain-v0.7.1-mdns.8-moss-0.16-wdocker"),
      ):
          machine.wait_until_succeeds(f"pgrep -u {user} -f '^{binary}'", timeout=300)
          pid = machine.succeed(f"pgrep -u {user} -f '^{binary}' | head -1").strip()
          exe = machine.succeed(f"readlink /proc/{pid}/exe").strip()
          assert exe == binary, (user, exe)

      # The 0.15 instance: its conductor runs, and its readings carry its own label.
      listing = machine.succeed("holochain-moss-commons wdocker list")
      assert "commons" in listing and "running" in listing, listing
      machine.succeed("systemctl start holochain-moss-commons-metrics.service")
      machine.wait_until_succeeds(
          "grep -q 'holochain_conductor_up{conductor=\"Moss commons\"} 1' /var/lib/prometheus-node-exporter-text-files/holochain-moss-commons.prom",
          timeout=300)
      machine.fail("grep -q 'conductor=\"Moss\"' /var/lib/prometheus-node-exporter-text-files/holochain-moss-commons.prom")
      machine.fail("systemctl cat holochain-moss-pilot-metrics.timer")

      # The 0.16 instance joins its own group from its invite file, and is
      # restarted once after the join (a state, not a message, #106).
      machine.wait_until_succeeds("${pilotWdocker} list-apps pilot | grep -q \"installed_app_id: 'group#\"", timeout=600)
      machine.wait_until_succeeds("test -e /var/lib/holochain-moss-pilot/.restarted-after-join", timeout=600)
      machine.wait_until_succeeds("test $(journalctl -u holochain-moss-pilot --no-pager | grep -c 'Daemon ready.') -ge 2", timeout=300)
      assert machine.succeed("systemctl show holochain-moss-pilot-join -p Result --value").strip() == "success"
      machine.wait_until_succeeds("${pilotWdocker} list-groups pilot | grep -q ENABLED", timeout=300)
      machine.fail("journalctl --no-pager | grep -q ${seed}")

      # Restarting one instance leaves the other alone.
      commons_before = ready_count("holochain-moss-commons")
      pilot_pid = machine.succeed("systemctl show holochain-moss-pilot -p MainPID --value").strip()
      machine.succeed("systemctl restart holochain-moss-commons")
      machine.wait_until_succeeds(
          f"test $(journalctl -u holochain-moss-commons --no-pager | grep -c 'Daemon ready.') -gt {commons_before}", timeout=300)
      assert machine.succeed("systemctl show holochain-moss-pilot -p MainPID --value").strip() == pilot_pid
      machine.succeed("systemctl is-active holochain-moss-pilot.service")
      machine.succeed("${pilotWdocker} list-apps pilot | grep -q \"installed_app_id: 'group#\"")
    '';
  }
