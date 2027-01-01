{ pkgs }:
pkgs.runCommandLocal "kintsugi-workarounds-agent"
  {
    nativeBuildInputs = [
      pkgs.git
      pkgs.jq
      pkgs.util-linux
    ];
  }
  ''
    export HOME=$PWD REPAIR_DIR=$PWD/sessions CONFIGURATION=$PWD/checkout REMIND_SECONDS=0
    export INSTRUCTIONS="general rules" WORKAROUND_INSTRUCTIONS="merge rule"
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t
    git init -q -b main upstream
    echo '[]' >upstream/found.json
    git -C upstream add . && git -C upstream commit -qm one
    git clone -q upstream checkout

    mkdir bin
    {
      echo '#!${pkgs.runtimeShell}'
      echo '[ "$*" = "workarounds --test --json" ] || exit 2'
      echo 'cat found.json'
      echo '[ ! -e unreadable ]'
    } >bin/kin
    chmod +x bin/kin
    export PATH=$PWD/bin:$PATH

    cat >filter-fixture.json <<'EOF'
    [{"name":"goneAll","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove goneAll.","due":"Review goneAll.","fixed":"Remove goneAll fixed."},"probe":null},
     {"name":"kept","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove kept.","due":"Review kept.","fixed":"Remove kept fixed."},"probe":null},
     {"name":"dueKept","scope":"NixOS","host":"h1","reviewBy":"2026-01-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove dueKept.","due":"Review dueKept.","fixed":"Remove dueKept fixed."},"probe":null},
     {"name":"keptUnclear","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove keptUnclear.","due":"Review keptUnclear.","fixed":"Remove keptUnclear fixed."},"probe":null},
     {"name":"unclearOnly","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove unclearOnly.","due":"Review unclearOnly.","fixed":"Remove unclearOnly fixed."},"probe":{"attr":"a-unclearOnly","program":"p-unclearOnly"}},
     {"name":"fixedAll","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove fixedAll.","due":"Review fixedAll.","fixed":"Remove fixedAll fixed."},"probe":{"attr":"a-fixed","program":"p-fixed"}}]
    [{"name":"goneAll","scope":"NixOS","host":"h2","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove goneAll.","due":"Review goneAll.","fixed":"Remove goneAll fixed."},"probe":null},
     {"name":"kept","scope":"NixOS","host":"h2","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove kept.","due":"Review kept.","fixed":"Remove kept fixed."},"probe":null},
     {"name":"dueKept","scope":"NixOS","host":"h2","reviewBy":"2026-01-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove dueKept.","due":"Review dueKept.","fixed":"Remove dueKept fixed."},"probe":null},
     {"name":"keptUnclear","scope":"NixOS","host":"h2","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove keptUnclear.","due":"Review keptUnclear.","fixed":"Remove keptUnclear fixed."},"probe":{"attr":"a-keptUnclear","program":"p-keptUnclear"}}]
    EOF
    jq -rs --arg today 2026-06-15 --argjson fixed '[["fixedAll","h1","a-fixed","p-fixed"]]' --argjson tested true --argjson unclear '[{"name":"unclearOnly","scope":"NixOS","text":"unclearOnly: its test failed with status 2 before it could tell"},{"name":"keptUnclear","scope":"NixOS","text":"keptUnclear: its test failed with status 2 before it could tell"}]' --argjson json true -f ${../kin/workarounds.jq} filter-fixture.json >filtered.json
    jq -e '(map(.name) | sort) == ["dueKept", "fixedAll", "goneAll", "keptUnclear", "unclearOnly"]' filtered.json >/dev/null
    jq -e '([.[] | select(.name == "keptUnclear") | .act] | .[0][0] | contains("Keep its code while any host needs it")) and ([.[] | select(.name == "keptUnclear") | .act] | .[0][1] | contains("its test failed with status 2"))' filtered.json >/dev/null
    jq -e '([.[] | select(.name == "goneAll") | .act] | .[0] == ["Remove goneAll."])' filtered.json >/dev/null
    jq -e '([.[] | select(.name == "fixedAll") | .act] | .[0] == ["Remove fixedAll fixed."])' filtered.json >/dev/null
    jq -e '([.[] | select(.name == "unclearOnly") | .act] | .[0] == ["unclearOnly: its test failed with status 2 before it could tell"])' filtered.json >/dev/null
    jq -e '([.[] | select(.name == "dueKept") | .act] | .[0][0] | contains("Keep its code while any host needs it")) and ([.[] | select(.name == "dueKept") | .act] | .[0][0] | contains("Review dueKept."))' filtered.json >/dev/null

    cat ${../escalate/common.sh} ${../escalate/workarounds.sh} >check.sh
    run() { bash -euo pipefail check.sh; }
    prompts() { find sessions -name 'prompt-*' | wc -l; }
    publish() {
      printf '%s' "$1" >upstream/found.json
      git -C upstream add . && git -C upstream commit -qm next
    }
    entry() { printf '{"name":"%s","scope":"NixOS","hosts":["demo"],"act":["Remove %s."]}' "$1" "$1"; }

    run
    [ "$(prompts)" = 0 ]

    publish "[$(entry pin),$(entry patch)]"
    run
    [ "$(prompts)" = 1 ]
    cat sessions/*/prompt-* >message
    grep -q '^Workarounds to review or remove: patch, pin\.$' message
    grep -q '^Remove pin\.$' message
    [ "$(grep -n 'merge rule' message | cut -d: -f1)" -lt "$(grep -n 'general rules' message | cut -d: -f1)" ]

    run
    [ "$(prompts)" = 1 ]

    publish "[$(entry pin),$(entry patch),$(entry late)]"
    run
    [ "$(prompts)" = 2 ]
    [ "$(cat sessions/*/prompt-* | grep -c '^Remove pin\.$')" = 1 ]

    rm -r sessions
    run
    [ "$(prompts)" = 1 ]
    [ "$(git -C checkout rev-list --count HEAD)" = 1 ]

    rm -r sessions
    mkdir sessions
    touch upstream/unreadable
    publish "[$(entry pin)]"
    if run; then
      echo "an unreadable configuration passed" >&2
      exit 1
    fi
    [ "$(prompts)" = 0 ]
    touch $out
  ''
