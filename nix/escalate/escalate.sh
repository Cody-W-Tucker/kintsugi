if [ $# -ne 3 ]; then
  echo "usage: escalate <need> <summary> <runbook>" >&2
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
session=$(new_session)
title=${summary%%. *}
task=$(notify_as "$session" ask --quiet "${title:0:180}" <<<"$base"$'\n\n'"An agent is working on this and closes it once it is fixed.") || true
if [ -n "$task" ]; then
  notify_name=$(basename -- "$NOTIFY_COMMAND")
  base+=$'\n\n'"Once it is fixed, run: ${notify_name} done ${task}"
fi
if [ -n "$INSTRUCTIONS" ]; then
  base+=$'\n\n'"$INSTRUCTIONS"
fi
tell_agent "$session" "$base"
