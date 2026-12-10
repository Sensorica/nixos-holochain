# A test function, bound in nix/shared.nix and applied in nix/checks.nix.
# Guards the failure Moss hit in lightningrodlabs/moss#236: a conductor
# that ran for a while and then failed on every restart with "Failed to
# spawn Lair keystore in process". The keystore lives in the conductor's
# process, so the proof is that the same service, restarted, opens the
# same keystore with the same passphrase and answers again, after a clean
# stop, a restart and a kill (which leaves the keystore socket behind).
{
  adminCall,
  edgenodeNode,
  hcOnPath,
  pkgs,
  roomToWork,
  ...
}: {
  name,
  line ? "0.7",
  nodeExtra ? {},
}:
pkgs.testers.nixosTest {
  inherit name;
  nodes.machine = {
    imports = [edgenodeNode hcOnPath roomToWork nodeExtra];
    services.holochain.edgenode.enable = true;
  };
  testScript = ''
    import json

    admin = "${adminCall.${line}}"
    data = "/var/lib/holochain"

    def conductor_answers():
        machine.wait_until_succeeds(f"{admin} list-apps", timeout=300)

    def app_interface_ports():
        return [i["port"] for i in json.loads(machine.succeed(f"{admin} list-app-ws"))]

    def lair_state():
        # The keystore's config and store and the passphrase that opens
        # them; all three must be the very ones the next start finds. The
        # pid file and the sqlite shm and wal files change on every start
        # and are left out.
        return machine.succeed(
            f"cd {data} && sha256sum lair-passphrase ks/lair-keystore-config.yaml ks/store_file"
        )

    machine.wait_for_unit("holochain-conductor.service")
    machine.wait_for_open_port(4444)
    conductor_answers()

    # An app interface in the conductor's state is what tells a restarted
    # conductor from a fresh one: it comes back only if the conductor
    # reopened its own database.
    machine.succeed(f"{admin} add-app-ws 8888 --allowed-origins '*'")
    assert 8888 in app_interface_ports(), "app interface 8888 was not attached"
    machine.wait_for_open_port(8888)

    before = lair_state()
    machine.log("keystore before:\n" + before)
    assert "ks/" in before, f"no keystore files found:\n{before}"

    def assert_back(label):
        machine.wait_for_unit("holochain-conductor.service")
        machine.wait_for_open_port(4444)
        conductor_answers()
        machine.wait_for_open_port(8888)
        assert 8888 in app_interface_ports(), f"{label}: app interface 8888 did not come back"
        after = lair_state()
        assert after == before, f"{label}: keystore or passphrase changed:\n{before}\n---\n{after}"
        journal = machine.succeed("journalctl -u holochain-conductor --no-pager")
        assert "Failed to spawn Lair" not in journal, f"{label}: lair failed to spawn:\n{journal}"

    # 1. Clean stop, then start.
    machine.succeed("systemctl stop holochain-conductor.service")
    machine.wait_until_fails("systemctl is-active holochain-conductor.service")
    machine.wait_until_fails(f"{admin} list-apps")
    machine.succeed("systemctl start holochain-conductor.service")
    assert_back("after stop and start")

    # 2. Restart in one step.
    machine.succeed("systemctl restart holochain-conductor.service")
    assert_back("after restart")

    # 3. Killed outright: no shutdown, so whatever the keystore left
    # behind (its socket) is still there when systemd restarts the unit.
    machine.succeed("systemctl kill --signal=SIGKILL holochain-conductor.service")
    assert_back("after SIGKILL")
  '';
}
