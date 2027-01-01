#!/usr/bin/env bash
set -euo pipefail
cd "$STUBS"
name=${0##*/}

set_state() {
  local unit="$1"
  shift
  printf '%s\n' "$@" >"state-$unit"
}

show_state() {
  local unit="$1"
  local file="state-$unit"
  if [ ! -f "$file" ]; then
    echo inactive
    return
  fi
  head -n 1 "$file"
  if [ -n "$(sed -n '2p' "$file")" ]; then
    tail -n +2 "$file" >"$file.tmp"
    mv "$file.tmp" "$file"
  fi
}

case "${name#*-}" in
  agent)
    cat >>agent.in
    if [ -e merges ]; then
      git -C merges pull --quiet origin main
      if [ -e date-it ]; then
        echo '  reviewBy = "2030-01-01";' >merges/workaround.nix
        git -C merges add workaround.nix
      fi
      git -C merges commit --quiet --allow-empty -m "Fix the conflict"
      git -C merges push --quiet origin main
      echo "MERGED: $(cat fix 2>/dev/null || echo adapted) $(git -C merges rev-parse HEAD)"
      exit 0
    fi
    echo "The agent took over."
    ;;
  diagnose)
    cat >diagnose.in
    echo "DIAGNOSIS: $(cat diagnosis)"
    ;;
  journalctl) echo "the build log" ;;
  systemctl)
    case "$1" in
      show)
        skip=""
        for arg in "$@"; do
          if [ -n "$skip" ]; then
            skip=""
            continue
          fi
          case "$arg" in
            show | --value | --property=*) ;;
            --property) skip="yes" ;;
            *) show_state "$arg" ;;
          esac
        done
        ;;
      start)
        unit="${*: -1}"
        echo "$unit" >>retried
        case "$unit" in
          kintsugi-package-conflict-retry.service)
            outcome=inactive
            if [ -f retry-outcome ]; then
              outcome=$(cat retry-outcome)
            fi
            case "$outcome" in
              failed)
                set_state build inactive
                set_state upgrade inactive
                set_state "$unit" failed
                ;;
              activating)
                set_state build failed inactive
                set_state upgrade inactive
                set_state "$unit" activating inactive
                ;;
              *)
                set_state build inactive
                set_state upgrade inactive
                set_state "$unit" inactive
                ;;
            esac
            ;;
          *)
            echo "$unit" >>started
            if [ -f "start-state-$unit" ]; then
              set_state "$unit" "$(cat "start-state-$unit")"
            else
              set_state "$unit" inactive
            fi
            if [ -f "start-exit-$unit" ]; then
              exit "$(cat "start-exit-$unit")"
            fi
            ;;
        esac
        ;;
    esac
    ;;
  notify)
    case "$1" in
      ask)
        echo "ask ${*:2}" >>board
        cat >/dev/null
        id=$(wc -l <board)
        quiet=false
        title="${*:2}"
        if [ "${2:-}" = --quiet ]; then
          quiet=true
          title="${*:3}"
        fi
        jq -cn --arg session "${BOARD_SESSION:-}" --argjson id "$id" --arg title "$title" --argjson quiet "$quiet" '{session: $session, id: $id, title: $title, state: "open", closed_reason: null, quiet: $quiet, answer: null}' >>tasks
        echo "$id"
        ;;
      asked)
        if [ -s answers ]; then
          cat answers
        elif [ -f tasks ]; then
          jq -c --arg session "${BOARD_SESSION:-}" 'select(.session == $session) | del(.session)' tasks
        fi
        ;;
      done)
        echo "done $2" >>board
        if [ -f tasks ]; then
          jq -c --argjson id "$2" 'if .id == $id then .state = "closed" | .closed_reason = "done" else . end' tasks >tasks.tmp && mv tasks.tmp tasks
        fi
        ;;
      post) cat >>posts ;;
    esac
    ;;
esac
