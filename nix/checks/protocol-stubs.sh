#!/usr/bin/env bash
set -euo pipefail
cd "$STUBS"
name=${0##*/}
case "${name#*-}" in
  agent)
    cat >>agent.in
    if [ -e merges ]; then
      git -C merges commit --quiet --allow-empty -m "Fix the conflict"
      git -C merges push --quiet origin main
      echo "MERGED: $(git -C merges rev-parse HEAD)"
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
      show) cat state ;;
      start)
        echo "${*: -1}" >>retried
        echo inactive >state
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
