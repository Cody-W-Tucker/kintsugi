#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "$1" >&2
  head -50 "$STUBS"/* >&2 || true
  exit 1
}

export PATH=$PROGRAM_STUBS:$PATH HOME=$PWD
git config --global user.name check
git config --global user.email check@example.invalid
git config --global init.defaultBranch main

start() {
  STUBS=$PWD/$1
  export STUBS POLL_SECONDS=1
  mkdir -p "$STUBS" "state-$1"
  sed "s|/var/lib/kintsugi|$PWD/state-$1|g" "$2" >"escalate-$1"
  sed "s|/var/lib/kintsugi|$PWD/state-$1|g" "$3" >"sessions-$1"
  chmod +x "escalate-$1" "sessions-$1"
  echo "$4" >"$STUBS/diagnosis"
  printf 'failed\n' >"$STUBS/state-build"
  printf 'inactive\n' >"$STUBS/state-upgrade"
  printf 'inactive\n' >"$STUBS/state-kintsugi-package-conflict-retry.service"
  "./escalate-$1" --protocol package-conflict updates "The overnight build failed." "Fix it carefully."
}

until_posted() {
  local _ limit
  limit=${2:-120}
  for _ in $(seq "$limit"); do
    if grep -q "$1" "$STUBS/posts" 2>/dev/null; then
      return 0
    fi
    sleep 1
  done
  fail "nothing was posted that says: $1"
}

start left-alone "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" reboot-required
./escalate-left-alone --protocol package-conflict updates "The retry failed too." ""
[ "$(find state-left-alone/repair-sessions -name protocol | wc -l)" = 1 ] || fail "a running protocol was started twice"
./sessions-left-alone &
running=$!
until_posted "reboot-required, which is left alone"
kill "$running"
grep -q "the build log" "$STUBS/diagnose.in" || fail "the diagnosing agent did not get the evidence"
[ ! -e "$STUBS/agent.in" ] || fail "a reboot started the repair agent"
[ ! -e "$STUBS/retried" ] || fail "a reboot started a retry"
grep -qx "done 1" "$STUBS/board" || fail "the quiet task was left open"

start asked "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" unclear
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

start dismissed "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" unclear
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

git init --quiet --bare upstream
git clone --quiet upstream seed 2>/dev/null
git -C seed commit --quiet --allow-empty -m "Break it"
git -C seed push --quiet origin main
git clone --quiet upstream repository
start repaired "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" package-conflict
git clone --quiet upstream "$STUBS/merges"
./sessions-repaired &
running=$!
until_posted "The retry succeeded"
kill "$running"
grep -qx "kintsugi-package-conflict-retry.service" "$STUBS/retried" || fail "the merged repair was not retried"
grep -qF "Fix it carefully." "$STUBS/agent.in" || fail "the repair agent lost the host's instructions"

report_update() {
  printf '%s\n' "$REPORT_SCRIPT" | sed "s|/nix/store/[^ ]*/bin/escalate|$PWD/escalate-$1|" >"report-$1"
  bash "report-$1" "$2"
}

start undated "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" unclear
rm -rf "state-undated/repair-sessions"
printf 'inactive\n' >"$STUBS/state-build"
git clone --quiet upstream "$STUBS/merges"
echo workaround >"$STUBS/fix"
report_update undated inputs@own.service
report_update undated inputs@own.service
report_update undated inputs@upstream.service
[ "$(find state-undated/repair-sessions -name protocol | wc -l)" = 2 ] || fail "each failed update did not get exactly one repair"
rm -rf "$(dirname "$(grep -lx "inputs@upstream.service" state-undated/repair-sessions/*/subject)")"
./sessions-undated &
running=$!
until_posted "without a dated entry"
kill "$running"
wait "$running" || true
[ ! -e "$STUBS/diagnose.in" ] || fail "a failed update was diagnosed instead of finished"
[ ! -e "$STUBS/retried" ] || fail "an undated workaround was retried"
grep -qF "Continue the unfinished branch." "$STUBS/agent.in" || fail "the agent was not told where the update is"

start dated "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" unclear
rm -rf "state-dated/repair-sessions"
printf 'inactive\n' >"$STUBS/state-build"
git clone --quiet upstream "$STUBS/merges"
echo workaround >"$STUBS/fix"
touch "$STUBS/date-it"
report_update dated inputs@own.service
./sessions-dated &
running=$!
until_posted "The retry succeeded"
kill "$running"
grep -qx "kintsugi-package-conflict-retry.service" "$STUBS/retried" || fail "the finished update was not built"

start overridden "$OVERRIDDEN_ESCALATE" "$OVERRIDDEN_SESSIONS" transient
git clone --quiet upstream "$STUBS/merges"
./sessions-overridden &
running=$!
until_posted "The retry succeeded"
kill "$running"
grep -qF "OWN FIXING RULES" "$STUBS/agent.in" || fail "the host's own response or prompt was not used"
if grep -qF "Choosing the fix" "$STUBS/agent.in"; then
  fail "the default prompt was sent beside the host's own"
fi

start never-started "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" transient
echo failed >"$STUBS/retry-outcome"
./sessions-never-started &
running=$!
until_posted "The retry failed."
kill "$running"
grep -qx "kintsugi-package-conflict-retry.service" "$STUBS/retried" || fail "the retry was not started"
if grep -q "retry succeeded" "$STUBS/posts"; then
  fail "a retry that never started a unit was reported as succeeded"
fi

start activating "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" transient
echo activating >"$STUBS/retry-outcome"
./sessions-activating &
running=$!
until_posted "The retry succeeded" 180
kill "$running"
grep -qx "kintsugi-package-conflict-retry.service" "$STUBS/retried" || fail "the retry was not started"

start stale-retry "$CONFIGURED_ESCALATE" "$CONFIGURED_SESSIONS" transient
printf 'inactive\n' >"$STUBS/state-build"
printf 'failed\n' >"$STUBS/state-kintsugi-package-conflict-retry.service"
./sessions-stale-retry &
running=$!
until_posted "in order again"
kill "$running"
[ ! -e "$STUBS/diagnose.in" ] || fail "a stale failed retry diagnosed a healthy system"

fresh_retry_stubs() {
  STUBS=$PWD/$1
  export STUBS
  mkdir -p "$STUBS"
}

fresh_retry_stubs retry-script-never-started
printf '1\n' >"$STUBS/start-exit-upgrade.service"
printf 'inactive\n' >"$STUBS/start-state-upgrade.service"
if "$RETRY_SCRIPT"; then
  fail "the retry script succeeded when a later unit never started"
fi
[ "$(grep -c '' "$STUBS/started")" = 2 ] || fail "the retry script did not start both units"
[ "$(head -n 1 "$STUBS/started")" = build.service ] || fail "the retry script started units out of order"
[ "$(tail -n 1 "$STUBS/started")" = upgrade.service ] || fail "the retry script did not reach the later unit"

fresh_retry_stubs retry-script-ran-and-failed
printf '1\n' >"$STUBS/start-exit-build.service"
printf 'failed\n' >"$STUBS/start-state-build.service"
if ! "$RETRY_SCRIPT"; then
  fail "the retry script failed when a unit ran and failed"
fi
[ "$(grep -c '' "$STUBS/started")" = 1 ] || fail "the retry script did not stop at the first failure"

fresh_retry_stubs retry-script-all-succeed
if ! "$RETRY_SCRIPT"; then
  fail "the retry script failed when every unit succeeded"
fi
[ "$(grep -c '' "$STUBS/started")" = 2 ] || fail "the retry script did not start both units"

start without "$WITHOUT_ESCALATE" "$WITHOUT_SESSIONS" reboot-required
./sessions-without &
running=$!
until_posted "The agent took over"
kill "$running"
[ ! -e "$STUBS/diagnose.in" ] || fail "a protocol the host does not use ran"
grep -qF "HOST INSTRUCTIONS" "$STUBS/agent.in" || fail "the ordinary agent lost its instructions"

touch "${out:?}"
