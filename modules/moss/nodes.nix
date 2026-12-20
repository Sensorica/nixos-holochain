# Moss always-online nodes as NixOS services, several per machine, one per
# group (I3, AD7): each instance of `services.holochain.moss.nodes.<name>` is
# wdocker's daemon, the headless part of Moss, hosting one Moss group and the
# tools its stewards tagged for always-online nodes, plus its readings on the
# dashboards. Each instance has its own unit, user, data directory and Moss
# line, so a 0.15 group and a 0.16 group can share one machine.
#
# Names. An instance `<name>` runs the unit `holochain-moss-<name>.service`
# as the user `holochain-moss-<name>`, in `/var/lib/holochain-moss-<name>`,
# with the helper command `holochain-moss-<name>`. One name is kept apart
# (N14, settled 2026-12-08): the instance named `moss-node` is where the single
# node of `services.holochain-moss-node` migrates (./holochain-moss-node.nix),
# and it keeps that node's user `moss-node`, data directory `/var/lib/moss-node`,
# helper `moss-node`, readings file `moss-node.prom` and conductor label
# `Moss`, so a machine that switches keeps its conductor, keystore and group
# with no data moved. Only its units take the new names. `namesOf` below is
# that rule, and the one place it is written.
#
# The daemon reads the conductor password on stdin and needs no terminal
# (`wdaemon NAME`, the same entry point `vmTestWdocker` starts), so systemd
# runs it under its own user with the password passed as a credential from a
# root-only file. It creates the conductor on its first start. On the 0.15
# line joining the group is the one step that still needs a person:
# `wdocker join-group` prompts at a terminal for the password, a profile name
# and a description, and the invite link carries the group's network seed,
# which must never reach a file. `<helper> join "INVITE_LINK"` runs it as the
# instance's user and restarts the daemon, which pings Moss only for the
# groups present when it starts (docs/moss-node.md).
#
# On the Moss 0.16 line the join needs no person: wdocker reads the password,
# the profile name and the node description from the environment and accepts an
# invite as an argument, so `inviteFile` names a root-only file holding the
# invite and a oneshot unit joins the group once and restarts the daemon (#166).
# The invite is the group's network seed and never reaches the Nix store or the
# journal. The same line points the node at a bootstrap and relay of your own
# (`bootstrapUrl`, `relayUrl`), which the Moss pilot needs because its members
# run Moss in dev mode against a server we host (#122).
#
# The readings are nixos-holochain's own conductor exporter under the conductor
# name "Moss" (the `moss-node` instance) or "Moss <name>" (any other), beside
# the edgenode's (one program, one set of HELP texts, which node_exporter needs
# when several files share its textfile directory, #47). The label keeps two
# instances on one machine apart. wdocker picks a random admin port and allowed
# origin at every start and writes both into its conductor config, so the
# exporter asks a small script for them on every run. Ported from athanor's
# mossNodeMetrics (athanor 539e648).
#
# wdocker comes from a Moss line of the registry (nix/lines.nix, I2), chosen
# by `line`; `package` stays as an override, and one on another Moss line is
# refused at evaluation.
{
  config,
  lib,
  pkgs,
  holochainLines,
  ...
}: let
  t = lib.types;
  mossCfg = config.services.holochain.moss;
  edge = config.services.holochain.edgenode;

  # The Moss line a wdocker is on (the line whose wdocker has its major.minor
  # version), or null for a build no line names.
  lineOf = pkg: let
    mm = lib.versions.majorMinor (lib.getVersion pkg);
  in
    lib.findFirst
    (n: lib.versions.majorMinor (lib.getVersion holochainLines.lines.${n}.wdocker) == mm)
    null
    holochainLines.mossLines;

  # The instance the single node of services.holochain-moss-node migrates to.
  legacyName = "moss-node";

  # Every name an instance puts on the machine (N14). The `moss-node` instance
  # keeps the single node's user, directories, files, helper and conductor
  # label; only its units are renamed. Any other instance takes
  # holochain-moss-<name> everywhere.
  namesOf = name: let
    legacy = name == legacyName;
    base =
      if legacy
      then "moss-node"
      else "holochain-moss-${name}";
  in {
    inherit legacy base;
    unit = "holochain-moss-${name}";
    joinUnit = "holochain-moss-${name}-join";
    metricsUnit = "holochain-moss-${name}-metrics";
    user = base;
    stateDir = "/var/lib/${base}";
    metricsStateDir = "${base}-metrics";
    command = base;
    prom = "${base}.prom";
    conductor =
      if legacy
      then "Moss"
      else "Moss ${name}";
    unitLabel =
      if legacy
      then "Moss node"
      else "Moss node (${name})";
    timerLabel =
      if legacy
      then "Moss readings (timer)"
      else "Moss readings, ${name} (timer)";
    adminEndpoint =
      if legacy
      then "moss-admin-endpoint"
      else "${base}-admin-endpoint";
    namesFile =
      if legacy
      then "moss-names.json"
      else "${base}-names.json";
  };

  exporter = pkgs.callPackage ../../observability/exporter.nix {
    hc = edge.hcPackage;
  };

  instance = {
    name,
    config,
    options,
    ...
  }: let
    # A host written before the registry sets `package` and no `line`: its
    # line is the one its wdocker is on, so it evaluates unchanged.
    packageLine =
      if options.package.highestPrio < (lib.mkOptionDefault null).priority
      then lineOf config.package
      else null;
  in {
    options = {
      enable = lib.mkOption {
        type = t.bool;
        default = true;
        description = ''
          Run this Moss node, its readings timer and its unit names on the
          dashboards. A declared instance is a wanted one, so the default is
          `true`; set `false` to keep the declaration and stop the node.
        '';
      };

      line = lib.mkOption {
        type = t.enum holochainLines.mossLines;
        default =
          if packageLine != null
          then packageLine
          else "moss-0.15";
        defaultText = lib.literalMD ''`"moss-0.15"`, or the line of `package` when it is set and `line` is not'';
        example = "moss-0.16";
        description = ''
          The Moss line (I2) this node and the group it joins are on.
          `"moss-0.15"` is Moss 0.15.8 with Holochain 0.6.1, the default;
          `"moss-0.16"` is Moss 0.16.0-rc.4 with the patched Holochain 0.7.1
          the Moss pilot runs. wdocker and the group it joins must be on the
          same line: an invite from the other line is refused. Only the 0.16
          line honours `bootstrapUrl`, `relayUrl` and `inviteFile`.
        '';
      };

      package = lib.mkOption {
        type = t.package;
        default = holochainLines.lines.${config.line}.wdocker;
        defaultText = lib.literalExpression "holochainLines.lines.\${line}.wdocker";
        description = ''
          wdocker, with the Holochain binary it runs. Must belong to `line`;
          one of another Moss line is refused at evaluation, with both lines
          named.
        '';
      };

      name = lib.mkOption {
        type = t.str;
        default = name;
        defaultText = lib.literalMD "the instance's name, `<name>`";
        example = "lab";
        description = "The wdocker conductor's name, a local label.";
      };

      passwordFile = lib.mkOption {
        type = t.str;
        example = "/var/lib/secrets/moss-node-password";
        description = ''
          A root-only file holding the conductor password, with no trailing
          newline. Only the path reaches the Nix store; systemd passes the file
          to the daemon as a credential and the daemon reads it on stdin. The
          same password is asked for once by the helper's `join`.
        '';
      };

      inviteFile = lib.mkOption {
        type = t.nullOr t.str;
        default = null;
        example = "/var/lib/secrets/moss-node-invite";
        description = ''
          A root-only file holding a Moss group invite (a link, or the bare
          `moss-<version>-...` code, with no trailing newline). This is what
          joins a group: when set, a oneshot unit joins the group once the
          daemon answers and restarts the daemon so Moss sees it online; a
          node that already holds a group does nothing, so the file is read
          only on the one start that joins. The invite carries the group's
          network seed: only the path reaches the Nix store, systemd passes the
          file as a credential, and the unit's output never prints the invite.
          Needs the 0.16 line, whose wdocker takes the profile name from the
          environment; on 0.15 join with the helper's `join`.

          Delete the file after the join if the machine's disk is not trusted
          with the seed; the group stays joined.
        '';
      };

      profileName = lib.mkOption {
        type = t.nullOr t.str;
        default = null;
        example = "holoport-01";
        description = "The name the node's profile takes inside the group when `inviteFile` joins it. `null` keeps wdocker's random `wdocker-xxxx`.";
      };

      nodeDescription = lib.mkOption {
        type = t.nullOr t.str;
        default = null;
        example = "Always-online node on node-01";
        description = "The description shown for the node in the group when `inviteFile` joins it. `null` keeps wdocker's default.";
      };

      bootstrapUrl = lib.mkOption {
        type = t.nullOr t.str;
        default = null;
        example = "https://bootstrap.example.org";
        description = ''
          The bootstrap server the node's conductor uses, in place of Moss's
          production one. A node and the members it serves must use the same
          server or they never find each other. `null` keeps wdocker's
          default. Needs the 0.16 line.
        '';
      };

      relayUrl = lib.mkOption {
        type = t.nullOr t.str;
        default = null;
        example = "https://bootstrap.example.org/relay";
        description = ''
          The iroh relay the node's conductor uses; `kitsune2-bootstrap-srv`
          serves it at `/relay` on the bootstrap's own port. `null` keeps
          wdocker's default. Needs the 0.16 line.
        '';
      };

      metrics.enable = lib.mkOption {
        type = t.bool;
        default = true;
        description = ''
          Write the node's readings for node_exporter (a timer every 30 s),
          which needs `services.holochain.edgenode` with its
          `nodeExporter`. The exporter asks the conductor through the
          edgenode's `hc`, so the conductor and that `hc` must be on one
          Holochain line: leave it on for the 0.15 line beside a 0.6
          edgenode, and turn it off for the 0.16 line, whose readings were not
          checked against any `hc` (#166).
        '';
      };

      group = lib.mkOption {
        type = t.str;
        default = "Moss group";
        example = "Commons";
        description = ''
          What the dashboards call the Moss group itself (every `group#` app
          on the conductor). A display name only: it does not choose or join
          a group, `inviteFile` (or the helper's `join`) does. The name is
          given from the exporter's second run on: its previous file says
          which group apps there are.
        '';
      };

      appletNames = lib.mkOption {
        type = t.attrsOf t.str;
        default = {};
        example = {"applet#uhc$e$k..." = "General chat";};
        description = ''
          What the dashboards call each Moss tool, keyed by its
          installed_app_id (`applet#...`, as the helper's `status` prints it).
          A tool left out reads by its kind and a number (Vines 1, Vines 2). A
          tool named here is also expected: when the conductor does not list
          it, it reads "Not running".
        '';
      };

      partNames = lib.mkOption {
        type = t.attrsOf (t.attrsOf t.str);
        default = {
          # dnas/ of lightningrodlabs/moss: the group DNA holds members'
          # profiles and the tools the group added, the foyer is the group's
          # own chat, and the assets DNA holds the relations between assets.
          Group = {
            group = "Members and tools";
            foyer = "Foyer";
            assets = "Asset links";
          };
          # lightningrodlabs/vines dna/workdir/happ.yaml: rVines bundles
          # threads.dna, rFiles files.dna.
          Vines = {
            rVines = "Messages";
            rFiles = "Files";
          };
        };
        description = ''
          What the dashboards call each part (DNA role) of each kind of Moss
          app, keyed by kind: "Group" for the group itself, else the tool's
          bundle name without Moss's leading "h". A role left out reads as its
          id with a one-letter prefix dropped.
        '';
      };
    };
  };

  # Everything one enabled instance puts on the machine.
  nodeConfig = instName: cfg: let
    n = namesOf instName;
    inherit (n) stateDir unit joinUnit metricsUnit;
    opt = "services.holochain.moss.nodes.${instName}";
    wdockerLine = lineOf cfg.package;
    wdockerData = "${stateDir}/.local/share/wdocker";
    out = "${toString edge.nodeExporter.textfileDirectory}/${n.prom}";
    metricsState = "/var/lib/${n.metricsStateDir}";

    # wdocker as the instance's user, with the instance's HOME, so its
    # commands find the conductor the daemon runs.
    asNode = pkgs.writeShellScript "${n.base}-as-user" ''
      exec ${pkgs.util-linux}/bin/runuser -u ${n.user} -- env HOME=${stateDir} ${cfg.package}/bin/wdocker "$@"
    '';

    # Joins the group the invite file names, once. The daemon creates the
    # conductor on its first start and a join needs it running, so the script
    # retries until `list-apps` answers; a group app already installed means
    # there is nothing to do, which is what makes every later start a no-op.
    #
    # The node has to be restarted once after the group is installed, whichever
    # way it got there (#106): `join-group` can exit non-zero after installing
    # the group, and a retry then finds it already there. So every path that
    # finds the group installed asks for the restart until the restart unit has
    # recorded it (`.restarted-after-join`). The record is never cleared: a node
    # joins one group, and joining another means a fresh state directory.
    #
    # wdocker prints the invite it was given and, on success, the installed app
    # (whose manifest carries the network seed), so its output goes to a private
    # file and the journal gets only a reason that cannot echo the invite.
    joinScript = pkgs.writeShellScript "${n.base}-join" ''
      set -u
      PATH=${lib.makeBinPath [pkgs.coreutils pkgs.gnugrep pkgs.gnused]}
      export HOME=${stateDir}
      export WDOCKER_PASSWORD
      WDOCKER_PASSWORD=$(cat "$CREDENTIALS_DIRECTORY/password")
      ${lib.optionalString (cfg.profileName != null) "export WDOCKER_PROFILE_NAME=${lib.escapeShellArg cfg.profileName}"}
      ${lib.optionalString (cfg.nodeDescription != null) "export WDOCKER_NODE_DESCRIPTION=${lib.escapeShellArg cfg.nodeDescription}"}
      wdocker=${cfg.package}/bin/wdocker
      out=$(mktemp)
      trap 'rm -f "$out"' EXIT

      tries=0
      until "$wdocker" list-apps ${lib.escapeShellArg cfg.name} >"$out" 2>&1; do
        tries=$((tries + 1))
        if [ "$tries" -ge 60 ]; then
          echo "${n.base}-join: the conductor did not answer in 10 minutes; see 'journalctl -u ${unit}'" >&2
          exit 1
        fi
        sleep 10
      done

      # join-group installs the group app and then enables it; on a slow machine
      # the enable step can fail after the install, leaving the group DISABLED
      # (#120), and no restart enables it again. So until the join's restart is
      # recorded, every group still DISABLED is enabled here. After that a
      # disabled group is the operator's choice and is left alone.
      enableJoined() {
        [ -e ${stateDir}/.restarted-after-join ] && return 0
        "$wdocker" list-groups ${lib.escapeShellArg cfg.name} 2>/dev/null |
          grep -oE '^uhC0k[A-Za-z0-9_-]+[[:space:]]+DISABLED' | cut -d' ' -f1 |
          while read -r hash; do
            if "$wdocker" enable-group ${lib.escapeShellArg cfg.name} "$hash" >/dev/null 2>&1; then
              echo "${n.base}-join: enabled group $hash, which the join had left disabled"
            else
              echo "${n.base}-join: could not enable group $hash; retrying on the next start" >&2
              return 1
            fi
          done
      }

      # Asks for the restart unless the restart unit has already recorded one.
      needRestart() {
        if [ ! -e ${stateDir}/.restarted-after-join ]; then
          enableJoined || exit 1
          echo "${n.base}-join: restarting the node so Moss sees the group online"
          touch ${stateDir}/.restart-after-join
        fi
      }

      if grep -q "installed_app_id: 'group#" "$out"; then
        echo "${n.base}-join: a group is already joined; nothing to do"
        needRestart
        exit 0
      fi

      if "$wdocker" join-group ${lib.escapeShellArg cfg.name} "$(cat "$CREDENTIALS_DIRECTORY/invite")" >"$out" 2>&1; then
        echo "${n.base}-join: joined the group"
        needRestart
      else
        echo "${n.base}-join: join-group failed" >&2
        # Only lines that cannot carry the invite or the seed.
        grep -oE 'invalid invite \((wrong-format|version-mismatch|invalid-seed|invalid-progenitor)\)|Failed to fetch resource|sha256 of the group happ[^,]*' "$out" >&2 || true
        # wdocker's own error lines, with the invite and every long token (a
        # seed, a hash, a key) taken out, so the reason reaches the journal.
        grep -iE 'error|failed|timed? ?out|refused' "$out" | grep -vFf "$CREDENTIALS_DIRECTORY/invite" |
          sed -E 's/[A-Za-z0-9+/=_-]{20,}/<redacted>/g' | head -n 20 | sed 's/^/${n.base}-join: wdocker: /' >&2 || true
        if "$wdocker" list-apps ${lib.escapeShellArg cfg.name} 2>/dev/null | grep -q "installed_app_id: 'group#"; then
          echo "${n.base}-join: the group is installed although join-group reported an error; treating it as joined" >&2
          needRestart
          exit 0
        fi
        echo "${n.base}-join: run '${n.command} join' at a terminal to see the whole error" >&2
        exit 1
      fi
    '';

    # Root, after the join: the daemon pings Moss only for the groups present
    # when it starts. The marker outlives a failed restart, so the retry still
    # restarts, and a restart that happened is recorded so later starts do not
    # repeat it.
    restartAfterJoin = pkgs.writeShellScript "${n.base}-restart-after-join" ''
      if [ -e ${stateDir}/.restart-after-join ]; then
        ${config.systemd.package}/bin/systemctl restart ${unit}.service &&
          touch ${stateDir}/.restarted-after-join && rm -f ${stateDir}/.restart-after-join
      fi
    '';

    helper = pkgs.writeShellScriptBin n.command ''
      set -eu
      name=${lib.escapeShellArg cfg.name}
      usage() {
        cat <<'EOF'
      Usage: ${n.command} COMMAND

        join "INVITE_LINK"  join the Moss group (asks for the conductor password,
                            a profile name and a description), then restart the
                            node so Moss sees it online. Keep the link out of
                            shell history: start the line with a space.
        status              the daemon's state, its groups and its apps
        logs                follow the daemon's journal
        restart             restart the daemon
        wdocker ARGS...     any wdocker command, as the node's user

      Run as root (sudo ${n.command} ...).
      EOF
      }
      [ "$(id -u)" -eq 0 ] || { echo "${n.command}: run as root (sudo ${n.command} ...)" >&2; exit 1; }
      cmd=''${1:-}
      [ $# -gt 0 ] && shift
      case $cmd in
        join)
          [ $# -eq 1 ] || { usage >&2; exit 2; }
          # join-group talks to the running conductor; without it, it asks every
          # question and only then fails on "No port file found".
          if ! systemctl is-active --quiet ${unit}.service; then
            echo "${n.command}: the node is not running; check '${n.command} logs' (is the password file written?) and join once it says 'Daemon ready.'" >&2
            exit 1
          fi
          ${asNode} join-group "$name" "$1"
          echo "Restarting the node so Moss sees it online in the new group..."
          systemctl restart ${unit}.service
          ;;
        status)
          systemctl --no-pager status ${unit}.service | head -5 || true
          ${asNode} list
          ${asNode} list-groups "$name"
          ${asNode} list-apps "$name"
          ;;
        logs) exec journalctl -f -u ${unit}.service ;;
        restart) exec systemctl restart ${unit}.service ;;
        wdocker) exec ${asNode} "$@" ;;
        -h|--help|help|"") usage ;;
        *) usage >&2; exit 2 ;;
      esac
    '';

    # Port first, origin second, on one line, as the exporter's --admin
    # expects. Nothing when the conductor config is not there, which the
    # exporter reads as a conductor that is down.
    adminEndpoint = pkgs.writeShellScript n.adminEndpoint ''
      PATH=${lib.makeBinPath [pkgs.coreutils pkgs.findutils pkgs.gnugrep pkgs.gnused]}
      cfgfile=$(find ${wdockerData} -path '*/conductors/${cfg.name}/conductor/conductor-config.yaml' 2>/dev/null | head -1)
      [ -n "$cfgfile" ] || exit 0
      port=$(grep -A3 admin_interfaces "$cfgfile" | grep -oE 'port: [0-9]+' | grep -oE '[0-9]+' | head -1)
      origin=$(grep -A6 admin_interfaces "$cfgfile" | grep -oE 'allowed_origins: .*' | sed -E 's/allowed_origins: //; s/["'"'"']//g')
      echo "$port $origin"
    '';

    # The names the exporter reads (see dht-metrics.jq): each named tool, the
    # part names of each tool kind, and the named tools as expected, so a tool
    # the conductor stops listing reads "Not running" instead of vanishing.
    staticNames = pkgs.writeText n.namesFile (builtins.toJSON {
      apps = lib.mapAttrs (_: name: {inherit name;}) cfg.appletNames;
      kinds = cfg.partNames;
      expected = lib.attrNames cfg.appletNames;
    });

    # Joins the group the invite names, once. See joinScript. It runs as the
    # node's user, so the conductor and its files stay that user's; only the
    # restart after the join is root's (the `+` on ExecStartPost).
    joinService = {
      description = "Join the Moss group of the invite file (wdocker, conductor ${cfg.name})";
      wantedBy = ["multi-user.target"];
      after = ["${unit}.service"];
      wants = ["${unit}.service"];
      serviceConfig = {
        Type = "oneshot";
        User = n.user;
        Group = n.user;
        # Both files are handed over as credentials, so a missing one fails
        # the unit with status=243/CREDENTIALS and names the path.
        LoadCredential = [
          "password:${cfg.passwordFile}"
          "invite:${cfg.inviteFile}"
        ];
        ExecStart = joinScript;
        ExecStartPost = "+${restartAfterJoin}";
        # A join that fails (no network, the conductor still starting) tries
        # again; one that has happened is a no-op.
        Restart = "on-failure";
        RestartSec = "60s";
        # Ten minutes of waiting for the conductor, plus the join.
        TimeoutStartSec = "20min";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        # The home is the state directory; the join writes the conductor's
        # config and a marker there.
        StateDirectory = n.base;
        StateDirectoryMode = "0700";
        WorkingDirectory = stateDir;
        UMask = "0077";
      };
    };

    metricsService = {
      description = "Export the Moss node's conductor and per-DHT metrics for node_exporter";
      path = [pkgs.jq];
      serviceConfig = {
        Type = "oneshot";
        PrivateTmp = true;
        StateDirectory = n.metricsStateDir;
      };
      script = ''
        set -u
        # The group apps and every app's kind, from a textfile the exporter
        # wrote: a group gets its name, and a tool the conductor stops
        # listing keeps its kind. A missing or unreadable file costs only that.
        names() {
          if ! jq -n --slurpfile static ${staticNames} --rawfile seen "$1" \
               --arg group ${lib.escapeShellArg cfg.group} -f ${./moss-node-names.jq} > /tmp/names.json; then
            cp ${staticNames} /tmp/names.json
          fi
        }
        export_to() {
          ${lib.getExe exporter} \
            --conductor ${lib.escapeShellArg n.conductor} \
            --admin ${adminEndpoint} \
            --names /tmp/names.json \
            --out "$1" \
            --state-dir "$2"
        }

        seen=${lib.escapeShellArg out}
        [ -r "$seen" ] || seen=/dev/null
        names "$seen"
        # The previous file lists no group (the first run, or a conductor
        # that was never up): a trial run into /tmp, with running totals of
        # its own, finds the group first, so the dashboards never see it
        # named "Group" for one run.
        if ! grep -q '^holochain_app_info{[^}]*app_id="group#' "$seen"; then
          mkdir -p /tmp/trial-state
          if export_to /tmp/trial.prom /tmp/trial-state; then
            names /tmp/trial.prom
          fi
        fi
        export_to ${lib.escapeShellArg out} ${metricsState}
      '';
    };

    metricsTimer = {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnBootSec = "1min";
        OnUnitActiveSec = "30s";
      };
    };
  in {
    assertions = [
      {
        assertion = builtins.match "[a-z0-9][a-z0-9-]*" instName != null && builtins.stringLength n.user <= 32;
        message = "${opt}: an instance name is lower-case letters, digits and dashes, and short enough that the user ${n.user} stays within 32 characters.";
      }
      {
        assertion = wdockerLine == null || wdockerLine == cfg.line;
        message = ''
          ${opt} takes pieces from two Moss lines: its line is "${cfg.line}", but package (${lib.getName cfg.package} ${lib.getVersion cfg.package}) is on line "${toString wdockerLine}".
          Set ${opt}.line = "${toString wdockerLine}", or drop package to take the wdocker of line "${cfg.line}".
        '';
      }
      {
        assertion = !cfg.metrics.enable || (edge.enable && edge.nodeExporter.enable);
        message = ''
          ${opt} uses the node exporter from nixosModules.holochain-edgenode for its readings.
          Set services.holochain.edgenode.enable and services.holochain.edgenode.nodeExporter.enable to true,
          or set ${opt}.metrics.enable = false to run the node without readings.
        '';
      }
      {
        assertion = (cfg.bootstrapUrl == null && cfg.relayUrl == null) || (cfg.package.overridesBootstrap or false);
        message = "${opt}.bootstrapUrl and relayUrl need a wdocker that reads WDOCKER_BOOTSTRAP_URL and WDOCKER_RELAY_URL: set ${opt}.line = \"moss-0.16\".";
      }
      {
        assertion = cfg.inviteFile == null || (cfg.package.takesInviteFromEnvironment or false);
        message = "${opt}.inviteFile needs a wdocker that joins a group without a terminal (WDOCKER_PASSWORD, WDOCKER_PROFILE_NAME): set ${opt}.line = \"moss-0.16\", or join with `${n.command} join`.";
      }
    ];

    users.${n.user} = {
      isSystemUser = true;
      group = n.user;
      home = stateDir;
    };
    groups.${n.user} = {};

    services =
      {
        ${unit} = {
          description = "Moss always-online node (wdocker daemon, conductor ${cfg.name})";
          wantedBy = ["multi-user.target"];
          after = ["network-online.target"];
          wants = ["network-online.target"];
          environment =
            {HOME = stateDir;}
            // lib.optionalAttrs (cfg.bootstrapUrl != null) {WDOCKER_BOOTSTRAP_URL = cfg.bootstrapUrl;}
            // lib.optionalAttrs (cfg.relayUrl != null) {WDOCKER_RELAY_URL = cfg.relayUrl;};
          serviceConfig = {
            User = n.user;
            Group = n.user;
            StateDirectory = n.base;
            StateDirectoryMode = "0700";
            WorkingDirectory = stateDir;
            LoadCredential = "password:${cfg.passwordFile}";
            # An empty password file is refused before wdaemon sees it: given an
            # empty password, wdaemon creates the conductor with it and exits 0
            # (the pilot's first Holoport, 2026-09-27).
            ExecStartPre = "${pkgs.runtimeShell} -c 'test -s \"$CREDENTIALS_DIRECTORY/password\" || { echo \"${n.base}: ${cfg.passwordFile} is empty; write the conductor password into it\" >&2; exit 1; }'";
            ExecStart = "${pkgs.runtimeShell} -c 'exec ${cfg.package}/bin/wdaemon ${lib.escapeShellArg cfg.name} < \"$CREDENTIALS_DIRECTORY/password\"'";
            # An always-online node comes back whichever way the daemon ended.
            Restart = "always";
            RestartSec = "30s";
            # The conductor alone takes about 900 MB; the daemon checks the
            # group's tools every five minutes.
            TimeoutStopSec = "60s";
            NoNewPrivileges = true;
            PrivateTmp = true;
            ProtectSystem = "strict";
            ProtectHome = true;
          };
        };
      }
      // lib.optionalAttrs (cfg.inviteFile != null) {${joinUnit} = joinService;}
      // lib.optionalAttrs cfg.metrics.enable {${metricsUnit} = metricsService;};

    timers = lib.optionalAttrs cfg.metrics.enable {${metricsUnit} = metricsTimer;};

    packages = [helper];

    units =
      {
        "${unit}.service" = {
          # wdocker's version, and the Holochain it brings, from the package.
          name = n.unitLabel;
          inherit (n) conductor;
          version = lib.getVersion cfg.package;
          holochainVersion = cfg.package.holochainVersion or "";
        };
      }
      // lib.optionalAttrs cfg.metrics.enable {"${metricsUnit}.timer" = n.timerLabel;};
  };

  # What each enabled instance puts on the machine, one record per instance.
  parts = lib.mapAttrsToList nodeConfig (lib.filterAttrs (_: cfg: cfg.enable) mossCfg.nodes);

  dashboards = pkgs.runCommand "holochain-moss-dashboards" {nativeBuildInputs = [pkgs.jq];} ''
    mkdir -p $out
    jq --arg title ${lib.escapeShellArg mossCfg.dashboard.title} '.title = $title' \
      ${../../observability/dashboards-moss/moss-node.json} > $out/moss-node.json
  '';
in {
  imports = [
    ../holochain/holochain-edgenode.nix
    ../holochain/holochain-services.nix
  ];

  options.services.holochain.moss = {
    nodes = lib.mkOption {
      type = t.attrsOf (t.submodule instance);
      default = {};
      example = lib.literalExpression ''
        {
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
        }
      '';
      description = ''
        Moss always-online nodes on this machine, one per group, keyed by
        instance name. Each instance `<name>` runs the unit
        `holochain-moss-<name>.service` as the user `holochain-moss-<name>`,
        with its data in `/var/lib/holochain-moss-<name>`, the helper command
        `holochain-moss-<name>`, and readings under the conductor label
        `Moss <name>`.

        The instance named `moss-node` is the one the single node of
        `services.holochain-moss-node` migrates to, and it keeps that node's
        user `moss-node`, data directory `/var/lib/moss-node`, helper
        `moss-node` and conductor label `Moss`: switching keeps its conductor,
        keystore and group, with no data moved. Only its units are renamed,
        to `holochain-moss-moss-node.service` and its `-join` and `-metrics`
        companions.
      '';
    };

    # Machine-wide: the monitor enables the page even when it runs no Moss node.
    dashboard = {
      enable = lib.mkOption {
        type = t.bool;
        default = config.services.grafana.enable;
        defaultText = lib.literalExpression "config.services.grafana.enable";
        description = ''
          Provision the Moss node page in this machine's Grafana. It lists every
          Moss node the monitor's Prometheus scrapes under the conductor label
          `Moss`, so the monitor node enables it even when it runs no Moss node
          itself. One page per machine, outside the instances.
        '';
      };
      title = lib.mkOption {
        type = t.str;
        default = "Is the Moss group always online?";
        example = "Commons group on the Holoports";
        description = "The page's title.";
      };
    };
  };

  # Each section is named here rather than merged from the instances whole:
  # the module system has to know which options this module defines before it
  # reads `nodes`, which is itself configuration.
  config = lib.mkMerge [
    {
      assertions = lib.concatMap (p: p.assertions) parts;
      users.users = lib.mkMerge (map (p: p.users) parts);
      users.groups = lib.mkMerge (map (p: p.groups) parts);
      systemd.services = lib.mkMerge (map (p: p.services) parts);
      systemd.timers = lib.mkMerge (map (p: p.timers) parts);
      environment.systemPackages = lib.concatMap (p: p.packages) parts;
      services.holochain.services.units = lib.mkMerge (map (p: p.units) parts);
    }

    (lib.mkIf mossCfg.dashboard.enable {
      # A second dashboard provider, next to the dashboards the Grafana module
      # ships; Grafana reads both directories.
      services.grafana.provision.dashboards.settings.providers = [
        {
          name = "holochain-moss-node";
          type = "file";
          updateIntervalSeconds = 30;
          allowUiUpdates = false;
          disableDeletion = true;
          options.path = dashboards;
        }
      ];
    })
  ];
}
