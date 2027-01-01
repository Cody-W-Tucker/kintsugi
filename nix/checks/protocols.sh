#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "$1" >&2
  head -50 "$STUBS"/* >&2 || true
  exit 1
}

start() {
  STUBS=$PWD/$1
  export STUBS POLL_SECONDS=1
  mkdir -p "$STUBS" "state-$1"
  sed "s|/var/lib/kintsugi|$PWD/state-$1|g" "$2" >"escalate-$1"
  sed "s|/var/lib/kintsugi|$PWD/state-$1|g" "$3" >"sessions-$1"
  chmod +x "escalate-$1" "sessions-$1"
  echo "$4" >"$STUBS/diagnosis"
  "./escalate-$1" --protocol package-conflict updates "The overnight build failed." "Fix it carefully."
}

until_posted() {
  local _
  for _ in $(seq 60); do
    if grep -q "$1" "$STUBS/posts" 2>/dev/null; then
      return 0
    fi
    sleep 1
  done
  fail "nothing was posted that says: $1"
}

start left-alone "$APPROVED_ESCALATE" "$APPROVED_SESSIONS" reboot-required
./escalate-left-alone --protocol package-conflict updates "The retry failed too." ""
[ "$(find state-left-alone/repair-sessions -name protocol | wc -l)" = 1 ] || fail "a running protocol was started twice"
./sessions-left-alone &
running=$!
until_posted "only needs a reboot"
kill "$running"
grep -q "the build log" "$STUBS/diagnose.in" || fail "the diagnosing agent did not get the evidence"
[ ! -e "$STUBS/agent.in" ] || fail "a reboot started the repair agent"
[ ! -e "$STUBS/retried" ] || fail "a reboot started a retry"
grep -qx "done 1" "$STUBS/board" || fail "the quiet task was left open"

start asked "$APPROVED_ESCALATE" "$APPROVED_SESSIONS" unclear
./sessions-asked &
running=$!
until_posted "I asked the person"
[ ! -e "$STUBS/agent.in" ] || fail "an unclear cause started the repair agent"
sessions_before=$(find state-asked/repair-sessions -mindepth 1 -maxdepth 1 -type d | wc -l)
./escalate-asked --protocol package-conflict updates "The retry failed too." "" 2>skipped-asked
grep -q "still open" skipped-asked || fail "a report beside an open question did not say why it was skipped"
[ "$(find state-asked/repair-sessions -mindepth 1 -maxdepth 1 -type d | wc -l)" = "$sessions_before" ] || fail "a report beside an open question started another session"
echo '{"id":2,"title":"What now?","state":"closed","closed_reason":"answered","answer":"Free some space","quiet":false}' >"$STUBS/answers"
until_posted "The agent took over"
kill "$running"
for expected in "The overnight build failed." "What happened so far:" "Free some space" "HOST INSTRUCTIONS"; do
  grep -qF "$expected" "$STUBS/agent.in" || fail "the answering agent was not told: $expected"
done
./escalate-asked --protocol package-conflict updates "The overnight build failed." "Fix it carefully."
[ "$(find state-asked/repair-sessions -mindepth 1 -maxdepth 1 -type d | wc -l)" = $((sessions_before + 1)) ] || fail "an answered question kept suppressing reports"

start dismissed "$APPROVED_ESCALATE" "$APPROVED_SESSIONS" unclear
./sessions-dismissed &
running=$!
until_posted "I asked the person"
sessions_before=$(find state-dismissed/repair-sessions -mindepth 1 -maxdepth 1 -type d | wc -l)
./escalate-dismissed --protocol package-conflict updates "The retry failed too." "" 2>skipped-dismissed
grep -q "still open" skipped-dismissed || fail "a report beside an open question was not skipped"
[ "$(find state-dismissed/repair-sessions -mindepth 1 -maxdepth 1 -type d | wc -l)" = "$sessions_before" ] || fail "a report beside an open question started another session"
echo '{"id":2,"title":"What now?","state":"closed","closed_reason":"dismissed","answer":null,"quiet":false}' >"$STUBS/answers"
until_posted "The agent took over"
kill "$running"
./escalate-dismissed --protocol package-conflict updates "The overnight build failed." "Fix it carefully."
[ "$(find state-dismissed/repair-sessions -mindepth 1 -maxdepth 1 -type d | wc -l)" = $((sessions_before + 1)) ] || fail "a dismissed question kept suppressing reports"

start outdated "$OUTDATED_ESCALATE" "$OUTDATED_SESSIONS" reboot-required
./sessions-outdated &
running=$!
until_posted "The agent took over"
kill "$running"
[ ! -e "$STUBS/diagnose.in" ] || fail "a version nobody approved was used"
grep -qF "HOST INSTRUCTIONS" "$STUBS/agent.in" || fail "the ordinary agent lost its instructions"

touch "${out:?}"
