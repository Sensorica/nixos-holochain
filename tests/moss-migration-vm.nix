# Called from nix/checks.nix with the per-system arguments of
# nix/shared.nix, on x86_64-linux only.
# The migration of the single Moss node to the instance `moss-node` (N14,
# settled 2026-12-08, #90), on a machine that switches:
#
#   1. The machine boots today's single node, from the module as it was
#      released before instances (this repository at 8fdd110, fetched by hash),
#      on the 0.16 line so it joins a group with no person and no network (an
#      unstewarded group made up for the test, as vmTestPilotNode does).
#   2. It switches to a configuration written with the instance,
#      `services.holochain.moss.nodes.moss-node`, from this tree.
#   3. The node is still in its group: the same group app, enabled, on the same
#      conductor, run by the same user from the same data directory, whose
#      keystore files are the ones written before the switch (same inode, same
#      birth time). Only the unit is renamed, `moss-node.service` to
#      `holochain-moss-moss-node.service`, and the old unit is gone. The join
#      unit under its new name finds the group and does not join again.
{
  inputs,
  pkgs,
  self,
  system,
  ...
}: let
  group = import ./fixtures/moss-group-0_16.nix {inherit pkgs;};
  p = self.packages.${system};
  seed = "migration-vm-test-seed-c40d";
  home = "/var/lib/moss-node";
  root = group.root home;
  wdocker = "runuser -u moss-node -- env HOME=${home} WDOCKER_PASSWORD=vmtest ${p.wdocker-0_16}/bin/wdocker";

  # nixos-holochain as released before instances: the single-node module that
  # machines run today.
  before = builtins.fetchTarball {
    url = "https://github.com/Sensorica/nixos-holochain/archive/8fdd110fc685e3d598862a321dafb50a43b1952e.tar.gz";
    sha256 = "17kv8xrmg5c99rw30064ngk3as73rrwr3x07f2sh5lsanc3rmvh7";
  };

  # What both configurations share: the machine, the secrets and the group.
  common = {
    virtualisation = {
      cores = 4;
      memorySize = 4096;
      diskSize = 8192;
    };
    networking.hostName = "machine";
    # Test machines cannot switch by default; this one has to.
    system.switch.enable = true;
    environment.etc = {
      "moss-node-password" = {
        text = "vmtest";
        mode = "0400";
      };
      "moss-node-invite" = {
        text = group.invite seed;
        mode = "0400";
      };
    };
    systemd.tmpfiles.rules = group.tmpfiles {
      user = "moss-node";
      inherit home;
      conductor = "pilot";
    };
  };

  # The node's settings, the same on both sides of the switch.
  node = {
    line = "moss-0.16";
    name = "pilot";
    passwordFile = "/etc/moss-node-password";
    inviteFile = "/etc/moss-node-invite";
    profileName = "vm-migrated-node";
    nodeDescription = "VM test node";
    metrics.enable = false;
  };
in
  pkgs.testers.nixosTest {
    name = "moss-migration";
    nodes = {
      # Today's configuration, on today's module. The module receives the line
      # registry the way the flake's export gives it.
      machine = {
        imports = ["${before}/modules/moss/holochain-moss-node.nix" common];
        _module.args.holochainLines = import ../nix/lines.nix {inherit self inputs system;};
        services.holochain-moss-node = node // {enable = true;};
      };
      # The same machine written with the instance. Never booted: the machine
      # above switches to it.
      after = {
        imports = [self.nixosModules.holochain-moss-node common];
        services.holochain.moss.nodes.moss-node = node;
      };
    };

    testScript = {nodes, ...}: ''
      def keystore():
          # The conductor's lair keystore: its store and its config, each with
          # its inode and birth time, and the config's hash. A keystore written
          # again would have new ones.
          files = " ".join(f"${root}/conductors/pilot/keystore/{f}" for f in ("store_file", "lair-keystore-config.yaml"))
          return machine.succeed(
              f"stat -c '%n %i %W' {files} && sha256sum ${root}/conductors/pilot/keystore/lair-keystore-config.yaml").strip()

      def apps():
          return machine.succeed("${wdocker} list-apps pilot")

      def group_ids(listing):
          ids = sorted(set(l.strip() for l in listing.splitlines() if "installed_app_id: 'group#" in l))
          assert ids, listing
          return ids

      # 1. Today's single node joins its group.
      machine.wait_for_unit("moss-node.service")
      machine.wait_until_succeeds("journalctl -u moss-node --no-pager | grep -q 'Daemon ready.'", timeout=300)
      machine.wait_until_succeeds("${wdocker} list-apps pilot | grep -q \"installed_app_id: 'group#\"", timeout=600)
      machine.wait_until_succeeds("test -e ${home}/.restarted-after-join", timeout=600)
      machine.wait_until_succeeds("${wdocker} list-groups pilot | grep -q ENABLED", timeout=300)
      assert machine.succeed("systemctl show moss-node -p User --value").strip() == "moss-node"
      machine.log(machine.succeed("find ${root}/conductors/pilot -maxdepth 2"))

      groups_before = group_ids(apps())
      keystore_before = keystore()
      home_before = machine.succeed("stat -c '%i %W %U %a' ${home}").strip()
      machine.log(f"before: groups {groups_before}, keystore {keystore_before}")

      # 2. The switch to the instance.
      machine.succeed("${nodes.after.system.build.toplevel}/bin/switch-to-configuration test")

      # 3. The old unit is gone, the new one runs as the same user in the same
      # directory, and the node is still in its group.
      machine.fail("systemctl is-active moss-node.service")
      machine.fail("systemctl cat moss-node.service")
      machine.wait_for_unit("holochain-moss-moss-node.service")
      machine.wait_until_succeeds(
          "journalctl -u holochain-moss-moss-node --no-pager | grep -q 'Daemon ready.'", timeout=300)
      assert machine.succeed("systemctl show holochain-moss-moss-node -p User --value").strip() == "moss-node"
      assert machine.succeed("systemctl show holochain-moss-moss-node -p WorkingDirectory --value").strip() == "${home}"
      assert machine.succeed("stat -c '%i %W %U %a' ${home}").strip() == home_before
      machine.succeed("moss-node --help | grep -q 'join \"INVITE_LINK\"'")

      machine.wait_until_succeeds("${wdocker} list-groups pilot | grep -q ENABLED", timeout=300)
      assert group_ids(apps()) == groups_before, (group_ids(apps()), groups_before)
      assert keystore() == keystore_before, (keystore(), keystore_before)

      # The join unit, under its new name, finds the group and does not join again.
      machine.wait_until_succeeds(
          "journalctl -u holochain-moss-moss-node-join --no-pager | grep -q 'a group is already joined'", timeout=600)
      assert machine.succeed("systemctl show holochain-moss-moss-node-join -p Result --value").strip() == "success"
      machine.fail("journalctl -u holochain-moss-moss-node-join --no-pager | grep -q 'joined the group'")
      machine.fail("journalctl --no-pager | grep -q ${seed}")
    '';
  }
