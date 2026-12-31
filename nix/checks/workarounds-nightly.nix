{ pkgs }:
pkgs.runCommandLocal "kintsugi-workarounds-nightly"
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
