# Moss always-online node

A Moss group stays reachable when at least one member is online. `wdocker` is Moss's headless node: a Holochain conductor plus a daemon that joins a group, answers Moss's presence pings and installs the group's tagged tools. This page runs it two ways: as NixOS services (#28), one per group and several per machine if need be, which is how the pilot's Holoports run it, and by hand on any x86_64 Linux machine with Nix.

## As a NixOS service

`nixosModules.holochain-moss-node` (`modules/moss/nodes.nix`, with the single node's old options in `modules/moss/holochain-moss-node.nix`) runs wdocker's daemon under systemd, with no terminal and no tmux. Each node is an instance of `services.holochain.moss.nodes.<name>`, one per Moss group, each with its own unit, user, data directory and Moss line (I3, #91). The module is not part of `nixosModules.default`, because every node runs a conductor beside the edgenode's. A node's `line` picks its wdocker from the line registry (`nix/lines.nix`): `"moss-0.15"`, the default, is Moss 0.15.8 with Holochain 0.6.1. With its readings on (the default), a node needs `services.holochain.edgenode` with its `nodeExporter` enabled, since the Moss readings go through the same exporter and textfile directory; an assertion says so when they are missing.

```nix
services.holochain.moss.nodes.commons = {
  passwordFile = "/var/lib/secrets/moss-commons-password";
  group = "Commons";
};
services.holochain.moss.dashboard.title = "Is the Commons group always online?";
```

The options of each instance (the full reference is [`module-options.md`](module-options.md)):

- `enable`: the node, its readings timer and its unit names on the dashboards, default `true` because a declared instance is a wanted one. The home page ("What is this machine running?") lists the node as "Moss node (NAME)" with wdocker's version, and its conductor with the Holochain wdocker brings (0.15.8 and 0.6.1 on the 0.15 line), both read from the package, not from the running node.
- `line`: the Moss line, `"moss-0.15"` or `"moss-0.16"`. `package` stays as an override; one on another Moss line is refused at evaluation, naming the instance and both lines.
- `name`: the wdocker conductor's name, a local label (default: the instance's name).
- `passwordFile`: a root-only file holding the conductor password, with no trailing newline. Only the path reaches the Nix store; systemd passes the file to the daemon as a credential (`LoadCredential`) and the daemon reads it on stdin. When the file is missing the unit fails with `status=243/CREDENTIALS` and retries every 30 s.
- `inviteFile`, `profileName`, `nodeDescription`, `bootstrapUrl`, `relayUrl`: the 0.16 line's join with no terminal and its own bootstrap and relay (below).
- `group`: what the dashboards call the Moss group itself (every `group#` app), from the exporter's second run on. A display name only: it does not choose a group, `inviteFile` or the helper's `join` does.
- `appletNames`: what the dashboards call each tool, keyed by its installed_app_id (`applet#...`, as the helper's `status` prints it). A named tool is also expected, so it reads "Not running" when the conductor stops listing it; a tool left out reads by its kind and a number (Vines 1, Vines 2).
- `partNames`: what the dashboards call each part (DNA role) of each kind of Moss app, keyed by kind. The defaults name the group's `group`, `foyer` and `assets` roles and Vines' `rVines` and `rFiles`.
- `metrics.enable`: the readings timer, default `true`; turn it off on the 0.16 line (below).

The Moss page is one per machine, outside the instances:

- `services.holochain.moss.dashboard.enable`: provision the Moss page in this machine's Grafana. It defaults to `config.services.grafana.enable`, so the monitor node gets the page even when it runs no Moss node; the page lists every Moss node its Prometheus scrapes, under the conductor label `Moss` (the instance `moss-node`) or `Moss NAME` (any other instance); a node that runs several instances shows the worst of them in its status tile.
- `services.holochain.moss.dashboard.title`: the page's title. The page's uid is `moss-node`; it is tagged `moss`, which is how the home page finds it to link to it.

What an instance `NAME` runs:

- The service `holochain-moss-NAME.service` runs `wdaemon NAME` as the system user `holochain-moss-NAME`, with `HOME=/var/lib/holochain-moss-NAME` (the state directory, mode 0700). The daemon creates the conductor on its first start; wdocker keeps it under `.local/share/wdocker/0.15.x/` there (`0.16.0-rc/` on the 0.16 line). The unit restarts on failure after 30 s.
- The helper `holochain-moss-NAME`, run as root: `holochain-moss-NAME join "INVITE_LINK"` runs `wdocker join-group` as the node's user (it asks for the conductor password, a profile name and a description) and then restarts the service, because the daemon pings Moss only for the groups present when it starts. Start the line with a space so the link stays out of shell history. `status` prints the unit's state, the conductor, its groups and its apps; `logs` follows the journal; `restart` restarts the daemon; `wdocker ARGS...` runs any wdocker command as the node's user.
- The timer `holochain-moss-NAME-metrics.timer` runs nixos-holochain's own conductor exporter every 30 s under the conductor name `Moss NAME`, into `holochain-moss-NAME.prom` in the edgenode's textfile directory, beside the edgenode's own file (one program, one set of HELP texts, #47). The label is what keeps two instances on one machine apart on the dashboards. wdocker picks a random admin port and allowed origin at every start and writes both into its conductor config, so the exporter reads them from there on every run. The unit reads as "Moss node (NAME)" and the timer as "Moss readings, NAME (timer)" on the node page.
- With `inviteFile`, the oneshot `holochain-moss-NAME-join.service` (below).

Joining a 0.15 group is the one step that stays at a terminal, because the invite link carries the group's network seed, which must never reach a file. Per instance, once: write the password file, then join.

```bash
printf '%s' "$(systemd-ask-password 'Moss conductor password:')" | install -m 0400 /dev/stdin /var/lib/secrets/moss-commons-password
```

```bash
 holochain-moss-commons join "INVITE_LINK"
```

`INVITE_LINK` is an invite from the group in Moss (group settings), in double quotes.

### Several nodes on one machine

Each instance is a node of its own: two groups on two Moss lines share one machine, for example the 0.15 group of a lab and the 0.16 pilot group.

```nix
services.holochain.moss.nodes = {
  commons = {
    passwordFile = "/var/lib/secrets/moss-commons-password";
    group = "Commons";
  };
  pilot = {
    line = "moss-0.16";
    passwordFile = "/var/lib/secrets/moss-pilot-password";
    inviteFile = "/var/lib/secrets/moss-pilot-invite";
    metrics.enable = false;
  };
};
```

An instance name is lower-case letters, digits and dashes, short enough that its user `holochain-moss-NAME` stays within 32 characters (17 characters at most); an assertion refuses any other.

### The single node, and how it migrates

`services.holochain-moss-node.*`, the single node every machine ran before instances, is kept: its options are aliases of the instance named `moss-node` (`services.holochain-moss-node.dashboard.*` of `services.holochain.moss.dashboard.*`), so a configuration written with them evaluates unchanged apart from the unit names. Reading `services.holochain-moss-node.enable` on a machine that never enabled the node still gives `false`.

The rule (N14, settled on 2026-12-08, #90): the instance `moss-node` keeps the single node's user `moss-node`, its data directory `/var/lib/moss-node`, its helper `moss-node`, its readings file `moss-node.prom`, its readings directory `/var/lib/moss-node-metrics` and its conductor label `Moss`. No data moves: the conductor, its keystore and the group it joined stay where they are. Only the units are renamed, like every instance's:

| Before | After |
|---|---|
| `moss-node.service` | `holochain-moss-moss-node.service` |
| `moss-node-join.service` | `holochain-moss-moss-node-join.service` |
| `moss-node-metrics.service`, `.timer` | `holochain-moss-moss-node-metrics.service`, `.timer` |

A switch stops the old unit and starts the new one on the same data, and the join unit finds the group already joined. Anything outside this flake that names the old unit (a `journalctl -u moss-node` launcher, a monitoring rule on the unit name) follows the new name. Writing the instance directly is the same machine:

```nix
services.holochain.moss.nodes.moss-node = {
  name = "commons";
  passwordFile = "/var/lib/secrets/moss-node-password";
  group = "Commons";
};
```

The checks: `checks.x86_64-linux.vmTestMossNode` starts the single node in a VM with no terminal, waits for "Daemon ready.", checks the user, the helper, the `holochain_conductor_up{conductor="Moss"} 1` reading and a restart, and boots a second machine without the password file that must never reach "Daemon ready."; `vmTestMossNodes` runs two instances on the 0.15 and 0.16 lines on one machine, each with its own conductor, user and data, the 0.15 one with its own readings label and the 0.16 one joining its own group; `vmTestMossMigration` boots the single node from the module as released before instances, joins a group, switches to the instance `moss-node` and checks the node is still in its group with the same keystore files; `mossNodesOptions` evaluates the names, the aliases (the old options give the very same system as the instance) and the refusals; `moss-dashboard`, `moss-dashboard-instances` (every query of the page, run through promtool on two instances and two conductors that are not Moss ones, must select the two instances and no other), `moss-dashboard-alone` (a tool whose members all went offline reads Node alone, and Lost contact when another node of the fleet runs it, in the table, the timeline and the tiles that count them) and `moss-names` check the page and the names program, each also run on broken copies of its input that it must reject.

### The 0.16 line

`packages.x86_64-linux.wdocker-0_16` is the same node on Moss 0.16 with the patched Holochain 0.7.1 the Moss pilot runs. An instance takes it through `line = "moss-0.16"` (setting `package` to it alone still works and lands on the same line), and with it three more things the 0.15 package cannot do: `inviteFile` joins the group at the first start with no terminal, `bootstrapUrl` and `relayUrl` point the node at a bootstrap and relay of your own, and `metrics.enable = false` runs the node without the readings. [The Moss pilot's node and bootstrap server](pilot-node.md) is the setup and says what is and is not shown.

**The invite is briefly on a command line.** wdocker 0.16.0-rc.4 takes the invite only as an argument of `join-group`: it has no way to read it from stdin, a file or the environment (#108). With `inviteFile`, the join unit therefore passes it on the command line of one `wdocker join-group` process. While that process runs, the invite, and with it the group's network seed, can be read in `/proc/<pid>/cmdline` by any user on the machine. The window opens when the join starts and closes when it ends, usually a few minutes on the first start, and it does not open again once the group is joined. Everything else keeps the invite private: the file is root-only and reaches the unit as a credential, wdocker's output goes to a private file, and the journal gets only the reasons a join failed, never the invite. Joining by hand does not avoid the window: the helper's `join` passes the invite on its own command line and on wdocker's, and leaves it in the shell's history. On a machine where other people have a shell, join while nobody else is logged in.

## By hand

The rest of this page runs the packaged `wdocker` by hand, which is what the service automates. It is still the way to try a group on a machine that is not NixOS.

### What the package is

`packages.x86_64-linux.wdocker-0_15` builds wdocker from the Moss monorepo at tag `v0.15.8` (the release whose desktop app bundles Holochain 0.6.1), not from npm: `@theweave/wdocker@0.15.4` on npm cannot start, because its manifest still points at `file:` workspaces that are not published.

It ships the Holochain 0.6.1 binary wdocker expects, fetched from the Holochain release and pinned to the sha256 Moss itself pins in `holochain-checksums.json`. The binary is patched for the Nix store, so NixOS needs no `nix-ld`, and wdocker never downloads a binary at runtime: the wrapper sets `WDOCKER_HOLOCHAIN_BINARY` to it. Setting that variable yourself points wdocker at another binary.

`wdocker --version` prints `0.15.4`, the version in wdocker's own `package.json` at that tag.

### Running it

Every command except the daemon prompts on a TTY (`@inquirer/prompts`), so run the node inside `tmux` or `screen`:

```bash
nix shell github:Sensorica/nixos-holochain#wdocker-0_15
```

```bash
wdocker run NAME
```

`run` creates the conductor, asks for a new password and stays attached, printing the daemon's log. `NAME` is any local label. In a second pane, join the group with an invite link from Moss, in double quotes; it asks for the conductor password, a profile name and a description for the node:

```bash
wdocker join-group NAME "INVITE_LINK"
```

The invite link carries the group's network seed (the part before `&progenitor=`). Do not commit it, paste it into an issue, or leave it in shell history (a leading space keeps it out when `HISTCONTROL=ignorespace`).

**Then restart the node.** The daemon sets up the ping and pong that make Moss show the node online only for groups that are present when it starts (`wdocker/src/daemon/daemon.ts`, lines 124 to 189 at `v0.15.8`). A group joined afterwards is hosted, but shows offline in Moss until the next start. Stop the attached `wdocker run` or `wdocker start` with Ctrl-C, then:

```bash
wdocker start NAME
```

Check the state with `wdocker list`, `wdocker list-groups NAME` and `wdocker list-apps NAME`. The group's DNA hash in `list-groups` is the group's id.

### Tools are joined only when tagged

The daemon checks the group every five minutes and installs only the tools a steward has marked for always-online nodes: in Moss, group settings, Group Tools, the tool's card, "always-online nodes should install this tool". In the code, it keeps the applets whose metadata carries the `always-online` tag (`daemon.ts` lines 294 to 295, the tag defined in `shared/group-client/src/types.ts` line 163). An untagged tool is never installed on the node.

A tagged tool can still fail with `sha256 of the fetched webhapp does not match` when the webhapp at the tool list's URL is not the build the group recorded. wdocker skips the download when `happs/<sha256>.happ` already holds the right bytes, and a Moss desktop keeps its installed tools the same way (`data/happs/<sha256>.happ`), so copying a member's stored hApp into the node's `happs` directory is the workaround found on 2026-09-27 (#28).

### Where things live

- Data: `~/.local/share/wdocker/0.15.x/` (the `0.15.x` part follows wdocker's breaking version). Each conductor sits under `conductors/NAME/`, hApps under `happs/`.

- The admin port and its allowed origin are random at each start, and written into `conductors/NAME/conductor/conductor-config.yaml`.

- The conductor keeps its keystore in process (lair in process) and unlocks it with the password the daemon reads on stdin.

- Network: bootstrap and signal at `https://bootstrap.moss.social` and `wss://bootstrap.moss.social`, relay at `https://iroh-relay.moss.social./` (`wdocker/src/const.ts` lines 12 to 28).

### What stays interactive

The one entry point that needs no TTY is the daemon itself: `wdaemon NAME` reads the conductor password on stdin, which is how the package's VM check (`checks.x86_64-linux.vmTestWdocker`) starts a conductor. Joining a group still needs `wdocker join-group` at a terminal. Moss added environment variables for a headless start later (lightningrodlabs/moss PR #224); they are not on tag `v0.15.8` and this package does not carry them. The service above drives the daemon over stdin, with the password as a systemd credential, and needs neither.
