protocol=""
if [ "${1:-}" = --protocol ] && [ $# -ge 2 ]; then
  protocol=$2
  shift 2
fi
subject=""
if [ -n "$protocol" ] && [ "${1:-}" = --subject ] && [ $# -ge 2 ]; then
  subject=$2
  shift 2
fi
if [ $# -ne 3 ]; then
  echo "usage: escalate [--protocol <name> [--subject <subject>]] <need> <summary> <runbook>" >&2
  exit 2
fi

need=$1
summary=$2
runbook=$3
if ! jq -e --arg need "$need" 'has($need)' "$NEEDS_FILE" >/dev/null; then
  echo "escalate: unknown need: $need" >&2
  exit 2
fi
experience=$(jq -r --arg need "$need" '.[$need].experience // ""' "$NEEDS_FILE")
partOf=$(jq -r --arg need "$need" '.[$need].partOf // ""' "$NEEDS_FILE")
parts=()
if [ -n "$summary" ]; then
  parts+=("$summary")
fi
if [ -n "$experience" ]; then
  threatens="This threatens: $experience"
  if [ -n "$partOf" ]; then
    threatens+=$'\n'"Part of: $partOf"
  fi
  parts+=("$threatens")
fi
if [ -n "$runbook" ]; then
  parts+=("For this problem: $runbook")
fi
base=$(
  IFS=$'\n'
  printf '%s' "${parts[*]}"
)
if [ -n "$protocol" ] && ! find_protocol "$protocol" >/dev/null; then
  echo "escalate: the protocol $protocol is not approved on this machine, so the agent gets this without it" >&2
  protocol=""
fi
same_subject() {
  [ "$(cat "$(dirname -- "$1")/subject" 2>/dev/null)" = "$subject" ]
}
if [ -n "$protocol" ]; then
  for running in "$REPAIR_DIR"/ses_kintsugi_*/protocol; do
    if [ -e "$running" ] && same_subject "$running" && grep -qxF -- "$protocol" "$running"; then
      echo "escalate: the protocol $protocol is already running and reports this failure itself" >&2
      exit 0
    fi
  done
  for handoff in "$REPAIR_DIR"/ses_kintsugi_*/handoff; do
    if [ ! -e "$handoff" ] || ! same_subject "$handoff"; then
      continue
    fi
    waiting=$(basename -- "$(dirname -- "$handoff")")
    if tasks=$(notify_as "$waiting" asked 2>/dev/null) && [ -n "$(jq -c 'select(.state == "open" and (.quiet | not))' <<<"$tasks" 2>/dev/null)" ]; then
      echo "escalate: the protocol $protocol already asked the person and that question is still open, so this report is skipped" >&2
      exit 0
    fi
  done
fi
session=$(new_session)
title=${summary%%. *}
task=$(notify_as "$session" ask --quiet "${title:0:180}" <<<"$base"$'\n\n'"An agent is working on this and closes it once it is fixed.") || true
if [ -n "$protocol" ]; then
  mkdir -p "$REPAIR_DIR/$session"
  printf '%s\n' "$task" >"$REPAIR_DIR/$session/protocol-task"
  if [ -n "$subject" ]; then
    printf '%s\n' "$subject" >"$REPAIR_DIR/$session/subject"
  fi
  printf '%s\n' "$protocol" >"$REPAIR_DIR/$session/protocol"
  tell_agent "$session" "$base"
  exit 0
fi
if [ -n "$task" ]; then
  notify_name=$(basename -- "$NOTIFY_COMMAND")
  base+=$'\n\n'"Once it is fixed, run: ${notify_name} done ${task}"
fi
if [ -n "$INSTRUCTIONS" ]; then
  base+=$'\n\n'"$INSTRUCTIONS"
fi
tell_agent "$session" "$base"
