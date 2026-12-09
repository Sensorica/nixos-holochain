# The single Moss node of services.holochain-moss-node, kept as aliases of the
# instance `services.holochain.moss.nodes.moss-node` (./nodes.nix), and its
# page as aliases of `services.holochain.moss.dashboard` (I3, migration rule
# N14, settled 2026-12-08 on #90).
#
# The migrated instance keeps the single node's user `moss-node`, its data
# directory `/var/lib/moss-node`, its helper `moss-node`, its readings file and
# its conductor label `Moss`: a machine that switches keeps its conductor, its
# keystore and its group, with no data moved. Only the units are renamed, to
# `holochain-moss-moss-node.service` and its `-join` and `-metrics` companions
# (./nodes.nix, `namesOf`).
#
# Why not `lib.mkRenamedOptionModule`: the renamed option would read through
# to `nodes.moss-node`, which does not exist on a machine that never enabled
# the node, so reading `services.holochain-moss-node.enable` there would fail
# instead of giving `false`; and the instance's `enable` defaults to `true`,
# which would turn the node on wherever any old option was set. So `enable`
# stays a real option with today's default, the instance exists only when it
# is true, and every other old option forwards its definitions, priorities
# included, with `lib.modules.mkAliasAndWrapDefsWithPriority`, the function the
# renamed-option modules use. Reading an old option gives the instance's value.
{
  config,
  options,
  lib,
  holochainLines,
  ...
}: let
  t = lib.types;
  cfg = config.services.holochain-moss-node;
  opts = options.services.holochain-moss-node;
  instance = "moss-node";
  node = config.services.holochain.moss.nodes.${instance};
  alias = lib.modules.mkAliasAndWrapDefsWithPriority lib.id;

  # An old option: no default of its own (so it is defined only where a host
  # sets it), hidden from the reference, and read through to the instance.
  old = path: type:
    lib.mkOption {
      inherit type;
      visible = false;
      description = "Alias of `services.holochain.moss.nodes.moss-node.${lib.concatStringsSep "." path}`.";
      apply = v:
        if cfg.enable
        then lib.getAttrFromPath path node
        else v;
    };

  # The instance's options an old one forwards to, by path.
  forwarded = [
    ["line"]
    ["package"]
    ["name"]
    ["passwordFile"]
    ["inviteFile"]
    ["profileName"]
    ["nodeDescription"]
    ["bootstrapUrl"]
    ["relayUrl"]
    ["metrics" "enable"]
    ["group"]
    ["appletNames"]
    ["partNames"]
  ];
  types = {
    line = t.enum holochainLines.mossLines;
    package = t.package;
    name = t.str;
    passwordFile = t.str;
    inviteFile = t.nullOr t.str;
    profileName = t.nullOr t.str;
    nodeDescription = t.nullOr t.str;
    bootstrapUrl = t.nullOr t.str;
    relayUrl = t.nullOr t.str;
    "metrics.enable" = t.bool;
    group = t.str;
    appletNames = t.attrsOf t.str;
    partNames = t.attrsOf (t.attrsOf t.str);
  };
  typeOf = path: types.${lib.concatStringsSep "." path};
in {
  imports = [./nodes.nix];

  options.services.holochain-moss-node =
    lib.recursiveUpdate {
      enable = lib.mkOption {
        type = t.bool;
        default = false;
        visible = false;
        description = ''
          Run the single Moss node, which is the instance
          `services.holochain.moss.nodes.moss-node` (the migration rule N14).
        '';
      };

      dashboard = {
        enable = lib.mkOption {
          type = t.bool;
          visible = false;
          description = "Alias of `services.holochain.moss.dashboard.enable`.";
          apply = _: config.services.holochain.moss.dashboard.enable;
        };
        title = lib.mkOption {
          type = t.str;
          visible = false;
          description = "Alias of `services.holochain.moss.dashboard.title`.";
          apply = _: config.services.holochain.moss.dashboard.title;
        };
      };
    }
    (lib.foldl' lib.recursiveUpdate {} (map (path: lib.setAttrByPath path (old path (typeOf path))) forwarded));

  config = {
    services.holochain.moss.nodes = lib.mkIf cfg.enable {
      ${instance} = lib.foldl' lib.recursiveUpdate {} (map (path: lib.setAttrByPath path (alias (lib.getAttrFromPath path opts))) forwarded);
    };
    services.holochain.moss.dashboard = {
      enable = alias opts.dashboard.enable;
      title = alias opts.dashboard.title;
    };
  };
}
