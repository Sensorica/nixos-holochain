# A Moss 0.16 group a VM can join with no network, as tests/pilot-node.nix
# does: an unstewarded group (`progenitor=null`) whose network seed exists
# only in the test, and the group hApp the packaged wdocker would download, put
# where wdocker looks for it before it tries to. Used by the Moss instance and
# migration tests (tests/moss-nodes-vm.nix, tests/moss-migration-vm.nix).
{pkgs}: let
  # The group hApp at the version and sha256 of the 0.16 wdocker's own
  # moss.config.json.
  sha256 = "636a7b752256e6b6aa4cd058962b609cbda3843d047bdc6533bac045a5e24a2c";
  happ = pkgs.fetchurl {
    url = "https://github.com/lightningrodlabs/moss/releases/download/group-happ-v0.16.0-rc.1/group.happ";
    inherit sha256;
  };
in {
  invite = seed: "weave-0.16://invite/${seed}&progenitor=null";

  # The 0.16 wdocker's data root under a node's HOME.
  root = home: "${home}/.local/share/wdocker/0.16.0-rc";

  # tmpfiles rules that place the group hApp and the conductor's settings in
  # the data directory of the node running as `user` in `home`, with the
  # conductor `conductor`.
  tmpfiles = {
    user,
    home,
    conductor,
  }: let
    own = "${user} ${user}";
    root = "${home}/.local/share/wdocker/0.16.0-rc";
  in [
    "d ${home} 0700 ${own} -"
    "d ${home}/.local 0700 ${own} -"
    "d ${home}/.local/share 0700 ${own} -"
    "d ${home}/.local/share/wdocker 0700 ${own} -"
    "d ${root} 0700 ${own} -"
    "d ${root}/happs 0700 ${own} -"
    "C ${root}/happs/${sha256}.happ 0600 ${own} - ${happ}"
    "d ${root}/conductors 0700 ${own} -"
    "d ${root}/conductors/${conductor} 0700 ${own} -"
    "f+ ${root}/conductors/${conductor}/._config.json 0600 ${own} - {\"checkForGroupsAndToolsFrequencySeconds\":300,\"defaultProfileName\":\"vm\",\"defaultNodeDescription\":\"vm\",\"rustLog\":\"warn\"}"
  ];
}
