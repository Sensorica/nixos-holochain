# Checks on the Moss node's metrics that need no VM.
#
# mossDashboard runs nixos-holochain's own label check on the Moss page
# together with the dashboards it ships: no machine key on a screen, every
# panel described, and no uid that one of them already uses. It also asks the
# tool table and the group's share to say in words why they are empty.
#
# mossDashboardInstances runs every query of the Moss page through promtool on
# the exporter's output for two Moss instances (the conductor labels `Moss` and
# `Moss commons`, as modules/moss/nodes.nix names them) and two conductors that
# are not Moss ones, and requires the page's series selectors to select the
# two instances and nothing else.
#
# mossDashboardAlone runs the page's two state queries on a tool whose peers all
# went offline: grey Node alone when no other node of the fleet runs its DNA,
# red Lost contact when one does (two always-online nodes cut off from each
# other) or when peers are known and silent.
#
# mossNames runs moss-node-names.jq on a previous exporter file, then feeds the
# names file it writes to nixos-holochain's dht-metrics.jq with the Moss
# conductor not answering, and reads what the dashboards would show: the group
# by its name, each tool by its Nix name and kind, both as expected apps.
#
# Each check is also run on broken copies of its input, one fault at a time,
# and must fail on every one for the reason it names: a check that cannot fail
# proves nothing.
{
  pkgs,
  nixos-holochain,
  # The exporter, for its jq programs (dht-metrics.jq and families.jq).
  exporter,
  # The rendered rule file and the exporter's runs on the fixture conductors,
  # for mossDashboardInstances.
  rules,
  runs,
  dashboard ? ../observability/dashboards-moss/moss-node.json,
  namesJq ? ../modules/moss/moss-node-names.jq,
}: {
  mossDashboard =
    pkgs.runCommand "moss-dashboard" {
      nativeBuildInputs = [pkgs.jq];
    } ''
      check() {
        jq -n -r -f ${nixos-holochain}/observability/tests/dashboard-labels.jq ${nixos-holochain}/observability/dashboards/*.json "$1" || return 1
        # The tool table and the group's share are empty exactly when the
        # Moss node reports nothing; each must say so in words, not with
        # Grafana's bare "No data" or a neutral "nobody to compare".
        jq -e '[.. | objects | select(.title? == "Is each tool connected and complete?" or .title? == "Group data held")
                | (.fieldConfig.defaults.noValue // "") | length > 0] | length == 2 and all' "$1" > /dev/null \
          || { echo "a panel says nothing when empty" >&2; return 1; }
      }
      check ${dashboard}

      broken() {
        local reason=$1 edit=$2
        jq "$edit" ${dashboard} > copy.json
        if cmp -s ${dashboard} copy.json; then
          echo "the edit for $reason changed nothing" >&2
          exit 1
        fi
        if check copy.json > broken.log 2>&1; then
          echo "still passes with $reason" >&2
          exit 1
        fi
        if ! grep -qF -- "$reason" broken.log; then
          echo "failed, but not for $reason:" >&2
          cat broken.log >&2
          exit 1
        fi
        echo "fails as it should: $reason"
      }
      broken "shows the label app_id" \
        '(.. | objects | select(.title? == "Items still on their way") | .targets[0].legendFormat) = "{{app_id}}"'
      broken "shows the column dna" \
        '(.. | objects | select(.title? == "Is each tool connected and complete?") | .transformations[] | select(.id == "filterFieldsByName") | .options.include.names) += ["dna"]'
      broken "has no description" \
        '(.. | objects | select(.title? == "Tools hosted") | .description) = ""'
      broken "is used by" '.uid = "holochain-node"'
      broken "a panel says nothing when empty" \
        'del(.. | objects | select(.title? == "Is each tool connected and complete?") | .fieldConfig.defaults.noValue)'
      touch $out
    '';

  mossDashboardInstances =
    pkgs.runCommand "moss-dashboard-instances" {
      nativeBuildInputs = [pkgs.jq pkgs.prometheus.cli];
    } ''
      # The Moss fixture as two instances of one machine, the default one and
      # the instance "commons", beside a conductor whose label only starts
      # like theirs ("Mossy") and the edgenode's ("Workshop").
      sed 's/conductor="Moss"/conductor="Moss commons"/g' ${runs}/moss-node.prom > commons.prom
      sed 's/conductor="Moss"/conductor="Mossy"/g' ${runs}/moss-node.prom > mossy.prom
      series() {
        cat "$@" | grep -v '^#' \
          | sed -E 's/^([a-z_]+)\{/\1{instance="homelab:9100",job="holochain-nodes",node="homelab",/' \
          | jq -R 'capture("^(?<s>.*) (?<v>[^ ]+)$")
              | {series: .s,
                 values: (if (.s | startswith("holochain_conductor_metrics_scrape_timestamp_seconds{"))
                          then "0+60x60" else "\(.v)+0x60" end)}' \
          | jq -s '. + [{series: "up{instance=\"homelab:9100\",job=\"holochain-nodes\",node=\"homelab\"}", values: "1+0x60"}]'
      }
      series ${runs}/moss-node.prom commons.prom mossy.prom ${runs}/holochain-conductor.prom > input.json

      # The promtool tests for one copy of the page: every series selector it
      # reads, with the node filled as Grafana fills it, plus the selector of
      # the node variable. Each one that names a conductor must select the two
      # Moss instances, and no other conductor.
      tests() {
        jq -c '[.panels[] | ., (.panels // [])[]] | .[] | (.targets // [])[] | {expr: (.expr | gsub("\\$node"; "homelab"))}' "$1" > exprs.jsonl
        jq -c '.templating.list[] | select(.name == "node") | {expr: (.definition | capture("^label_values\\((?<s>.*), node\\)$").s)}' "$1" >> exprs.jsonl
        jq -s -f ${nixos-holochain}/observability/tests/query-selectors.jq exprs.jsonl > selectors.json
        jq -n --slurpfile selectors selectors.json --slurpfile input input.json '
          [$selectors[0][] | select(contains("conductor="))] as $named
          | if ($named | length) < 10 then error("the page names its conductor in only \($named | length) selectors") else . end
          | {rule_files: ["${rules}"], evaluation_interval: "1m",
             tests: [{name: "the page reads every Moss instance",
                      interval: "1m", input_series: $input[0],
                      promql_expr_test: [$named[]
                        | {expr: "count by (conductor) (\(.)) > bool 0", eval_time: "30m",
                           exp_samples: [{labels: "{conductor=\"Moss\"}", value: 1},
                                         {labels: "{conductor=\"Moss commons\"}", value: 1}]}]}]}'
      }
      tests ${dashboard} > tests.json
      echo "selectors checked on two instances: $(jq '.tests[0].promql_expr_test | length' tests.json)"
      promtool test rules tests.json

      # Broken on purpose: the page as it was, reading only the conductor
      # named Moss, and a pattern that also takes a conductor whose label
      # merely starts with Moss. Each must fail.
      broken() {
        local reason=$1 from=$2 to=$3
        sed "s|$from|$to|g" ${dashboard} > copy.json
        if cmp -s ${dashboard} copy.json; then
          echo "the edit for $reason changed nothing" >&2
          exit 1
        fi
        tests copy.json > copy-tests.json
        if promtool test rules copy-tests.json > broken.log 2>&1; then
          echo "still passes with $reason" >&2
          exit 1
        fi
        echo "fails as it should: $reason"
      }
      broken "the page reading only the conductor named Moss" 'conductor=~\\"Moss( .+)?\\"' 'conductor=\\"Moss\\"'
      broken "a pattern that also takes Mossy" 'conductor=~\\"Moss( .+)?\\"' 'conductor=~\\"Moss.*\\"'
      touch $out
    '';

  mossDashboardAlone =
    pkgs.runCommand "moss-dashboard-alone" {
      nativeBuildInputs = [pkgs.jq pkgs.prometheus.cli];
    } ''
      # The promtool tests for one copy of the page: the State column of the
      # tool table and the timeline, on one tool, "Chat", with every node picked.
      # Codes: 2 Lost contact, 3 Node alone, 5 In step.
      tests() {
        jq '
          def query($title): [.panels[] | select(.title == $title) | .targets[] | select(.refId == "A") | .expr
            | gsub("\\$node"; ".*")] | if length == 1 then .[0] else error("no single query for \($title)") end;
          query("Is each tool connected and complete?") as $table
          | query("Who else has each tool open?") as $timeline
          # Chat on a node: how many peers it sees, and the seconds since it
          # heard from one.
          | def chat($node; $peers; $gossip):
              "instance=\"\($node):9100\",job=\"holochain-nodes\",node=\"\($node)\",conductor=\"Moss\"" as $at
              | "\($at),app_id=\"chat\",role=\"rVines\",dna=\"dnaC\"" as $key
              | [ {series: "up{instance=\"\($node):9100\",job=\"holochain-nodes\",node=\"\($node)\"}", values: "1+0x60"},
                  {series: "holochain_conductor_up{\($at)}", values: "1+0x60"},
                  {series: "holochain_conductor_metrics_scrape_timestamp_seconds{\($at)}", values: "0+60x60"},
                  {series: "holochain_dht_info{\($key),app_name=\"Chat\",app_kind=\"Vines\",part_name=\"Messages\",network_label=\"Chat: Messages\"}", values: "1+0x60"},
                  {series: "holochain_dht_peers{\($key)}", values: $peers},
                  {series: "holochain_dht_local_ops{\($key)}", values: "50+0x60"},
                  {series: "holochain_dht_peer_ops{\($key)}", values: "50+0x60"},
                  {series: "holochain_dht_seconds_since_gossip{\($key)}", values: $gossip} ];
            def reads($nodes; $time; $code): [
              {expr: "max by (node) (\($table))", eval_time: $time,
               exp_samples: [$nodes[] | {labels: "{node=\"\(.)\"}", value: $code}]},
              {expr: $timeline, eval_time: $time,
               exp_samples: [{labels: "{app_name=\"Chat\"}", value: $code}]} ];
          {rule_files: ["${rules}"], evaluation_interval: "1m",
           tests: [
             {name: "alone, the members gone: Node alone", interval: "1m",
              input_series: chat("lab-1"; "1x10 0x50"; "5+0x10 60+60x50"),
              promql_expr_test: (reads(["lab-1"]; "5m"; 5) + reads(["lab-1"]; "30m"; 3))},
             {name: "two fleet nodes cut off from each other: Lost contact", interval: "1m",
              input_series: (chat("lab-1"; "1x10 0x50"; "5+0x10 60+60x50") + chat("lab-2"; "1x10 0x50"; "5+0x10 60+60x50")),
              promql_expr_test: (reads(["lab-1", "lab-2"]; "5m"; 5) + reads(["lab-1", "lab-2"]; "30m"; 2))},
             {name: "peers known and nothing heard: Lost contact", interval: "1m",
              input_series: chat("lab-1"; "1+0x60"; "900+60x60"),
              promql_expr_test: reads(["lab-1"]; "30m"; 2)}
           ]}' "$1"
      }
      tests ${dashboard} > tests.json
      echo "expressions under test: $(jq '[.tests[].promql_expr_test[]] | length' tests.json)"
      promtool test rules tests.json

      # Broken on purpose, in one query at a time: a page that calls every node
      # with no peers alone, whoever else in the fleet runs the tool. It must
      # fail, and only on the two fleet nodes.
      for title in "Is each tool connected and complete?" "Who else has each tool open?"; do
        jq --arg title "$title" \
          '(.panels[] | select(.title == $title) | .targets[] | select(.refId == "A") | .expr) |= sub(" unless on [(]dna[)] [(]holochain:dna_nodes > 1[)]"; "")' \
          ${dashboard} > copy.json
        jq . ${dashboard} > same.json
        if cmp -s same.json copy.json; then
          echo "the edit of \"$title\" changed nothing" >&2
          exit 1
        fi
        tests copy.json > copy-tests.json
        if promtool test rules copy-tests.json > broken.log 2>&1; then
          echo "still passes with two cut-off fleet nodes reading as alone in \"$title\"" >&2
          exit 1
        fi
        cat broken.log
        jq 'del(.tests[] | select(.name | startswith("two fleet nodes")))' copy-tests.json > others.json
        test "$(jq '.tests | length' others.json)" = 2
        if ! promtool test rules others.json > others.log 2>&1; then
          echo "failed, but not only on the two fleet nodes:" >&2
          cat others.log >&2
          exit 1
        fi
        echo "fails as it should: \"$title\" without the fleet nodes clause"
      done
      touch $out
    '';

  mossNames =
    pkgs.runCommand "moss-names" {
      nativeBuildInputs = [pkgs.jq];
    } ''
      # The names Nix gives: one tool named, the part table of each kind.
      cat > static.json <<'EOF'
      {"apps": {"applet#uhc$e$kaaa": {"name": "General chat"}},
       "kinds": {"Vines": {"rVines": "Messages", "rFiles": "Files"}, "Group": {"group": "Members and tools"}},
       "expected": ["applet#uhc$e$kaaa"]}
      EOF
      # The exporter's previous file: the named tool, a tool Nix does not name,
      # and the group, as it writes them.
      cat > seen.prom <<'EOF'
      # HELP holochain_app_info An installed app.
      # TYPE holochain_app_info gauge
      holochain_app_info{conductor="Moss",app_id="applet#uhc$e$kaaa",app_name="General chat",app_kind="Vines",status="enabled"} 1
      holochain_app_info{conductor="Moss",app_id="applet#uhc$e$kbbb",app_name="Vines",app_kind="Vines",status="enabled"} 1
      holochain_app_info{conductor="Moss",app_id="group#4zHN/lmO=#null",app_name="Group",app_kind="Group",status="enabled"} 1
      holochain_dht_peers{conductor="Moss",app_id="group#4zHN/lmO=#null",role="group",dna="uhC0kx"} 0
      EOF

      check() {
        local program=$1
        jq -n --slurpfile static static.json --rawfile seen seen.prom --arg group Commons \
          -f "$program" > names.json || { echo "the names program failed" >&2; return 1; }
        # A first run, with no previous file, keeps the Nix names as they are.
        jq -n --slurpfile static static.json --rawfile seen /dev/null --arg group Commons \
          -f "$program" > first.json || { echo "the names program failed with no previous file" >&2; return 1; }
        jq -e --slurpfile s static.json '.apps == $s[0].apps and .expected == $s[0].expected' first.json > /dev/null \
          || { echo "a first run changes the Nix names" >&2; return 1; }

        # The Moss conductor does not answer: list-apps and the DHT reply are
        # null, so every app on the page comes from the names file.
        printf 'null\nnull\n%s\n' "$(cat names.json)" \
          | jq -n -r -L ${exporter.jqLib} --arg conductor Moss --argjson now 0 -f ${exporter.jqLib}/dht-metrics.jq > out.prom \
          || { echo "dht-metrics.jq failed on the names file" >&2; return 1; }
        want() {
          grep -qxF -- "$1" out.prom || { echo "$2: no line $1 in:" >&2; cat out.prom >&2; return 1; }
        }
        # check runs inside `if`, where a failing command does not stop it, so
        # every step returns its own failure.
        want 'holochain_app_info{conductor="Moss",app_id="group#4zHN/lmO=#null",app_name="Commons",app_kind="Group",status="expected"} 1' \
          "the group lost its name or its place among the expected apps" || return 1
        want 'holochain_app_info{conductor="Moss",app_id="applet#uhc$e$kaaa",app_name="General chat",app_kind="Vines",status="expected"} 1' \
          "the named tool lost its name or its kind" || return 1
        if grep -qF 'app_id="applet#uhc$e$kbbb"' out.prom; then
          echo "a tool Nix does not name became expected" >&2
          return 1
        fi
      }
      check ${namesJq}
      echo "the group, the named tool and their kinds reach the dashboards"

      broken() {
        local reason=$1 edit=$2
        sed -E "$edit" ${namesJq} > copy.jq
        if cmp -s ${namesJq} copy.jq; then
          echo "the edit for $reason changed nothing" >&2
          exit 1
        fi
        if check copy.jq > broken.log 2>&1; then
          echo "still passes with $reason" >&2
          exit 1
        fi
        if ! grep -qF -- "$reason" broken.log; then
          echo "failed, but not for $reason:" >&2
          cat broken.log >&2
          exit 1
        fi
        echo "fails as it should: $reason"
      }
      broken "the group lost its name or its place among the expected apps" 's/ \+ \$groups\)/)/'
      broken "the named tool lost its name or its kind" 's/^( *)\+ \(\.\[\$a\.id\] \/\/ \{\}\)\)\)\)/\1)))/'
      broken "a tool Nix does not name became expected" \
        's/select\(\.id \| startswith\("group#"\)\) \| \.id/.id/'
      touch $out
    '';
}
