#!/usr/bin/env bash
set -euo pipefail
cd "$STUBS"
name=${0##*/}
case "${name#*-}" in
  agent)
    cat >>agent.in
    echo "The agent took over."
    ;;
  diagnose)
    cat >diagnose.in
    echo "DIAGNOSIS: $(cat diagnosis)"
    ;;
  evidence) echo "the build log" ;;
  status) echo failed ;;
  head) echo 1111111111111111111111111111111111111111 ;;
  retry) echo "$1" >>retried ;;
  notify)
    case "$1" in
      ask)
        echo "ask ${*:2}" >>board
        cat >/dev/null
        wc -l <board
        ;;
      asked) cat answers 2>/dev/null || true ;;
      done) echo "done $2" >>board ;;
      post) cat >>posts ;;
    esac
    ;;
esac
