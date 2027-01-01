session_referenced() {
  local file
  [ -n "${ESCALATE_STATE_DIR:-}" ] && [ -d "$ESCALATE_STATE_DIR" ] || return 1
  for file in "$ESCALATE_STATE_DIR"/*/*.session; do
    if [ -d "${file%.session}" ] && grep -qxF -- "$(basename -- "$1")" "$file"; then
      return 0
    fi
  done
  return 1
}

collect_replies() {
  local tasks task id reply retention=$(((${REMIND_SECONDS:-0} + 59) / 60 + 1440))
  [ "$retention" -gt 10080 ] || retention=10080
  tasks=$(notify_as "$1" asked) || return 0
  while read -r task; do
    id=$(jq -r .id <<<"$task")
    if [ -e "$1/seen-$id" ]; then
      continue
    fi
    reply=$(jq -r 'if .closed_reason == "answered" then "The person answered \"\(.title)\":\n\(.answer // "The answer was deleted. Ask again.")"
      elif .closed_reason == "dismissed" and (.quiet | not) then "The person dismissed \"\(.title)\" without answering. Do not do what it asked about."
      else empty end' <<<"$task")
    if [ -n "$reply" ]; then
      if [ -n "$INSTRUCTIONS" ]; then
        reply+=$'\n\n'"$INSTRUCTIONS"
      fi
      tell_agent "$1" "$reply"
    fi
    touch "$1/seen-$id"
  done < <(jq -c 'select(.state == "closed")' <<<"$tasks")

  if [ -z "$(find "$1" \( -name 'prompt-*' -o -mmin -$retention \) -print -quit)" ] &&
    ! session_referenced "$1" &&
    ! jq -e 'select(.state == "open")' <<<"$tasks" >/dev/null; then
    (
      exec 8>>"$1.lock"
      flock 8
      if [ -z "$(find "$1" \( -name 'prompt-*' -o -mmin -$retention \) -print -quit 2>/dev/null)" ] && ! session_referenced "$1"; then
        rm -rf -- "$1"
      fi
    )
  fi
}

add_to_history() {
  if ! printf '**%s**\n\n%s\n' "$2" "${3:0:6000}" |
    BOARD_SESSION=$1 BOARD_FROM=repair timeout 60 "$NOTIFY_COMMAND" post repairs >/dev/null; then
    echo "kintsugi-repair-sessions: could not post $1's summary to the repairs channel" >&2
  fi
}

finish_protocol() {
  local session=$1 task
  printf '%s\n\nWhat happened so far:\n%s\n' "$2" "$3" >"$session/handoff"
  task=$(cat "$session/protocol-task" 2>/dev/null || true)
  if [ -n "$task" ] && ! notify_as "$session" "done" "$task" >/dev/null; then
    echo "kintsugi-repair-sessions: could not close task $task of $session" >&2
  fi
  rm -f "$session/protocol" "$session/protocol-task"
}

run_agent() {
  local session=$1 prompts=("$1"/prompt-*) text headline summary="" task="" status=0 agent_stopped=0 failed=("repair-failed" "Answers here do not start an agent.")
  local command=("$AGENT_COMMAND" "$1") limit=4h protocol=""
  if [ ! -e "${prompts[0]}" ]; then
    return 0
  fi
  text=$(cat "${prompts[@]}")
  if [ -e "$session/protocol" ]; then
    if protocol=$(find_protocol "$(cat "$session/protocol")"); then
      command=("$protocol" repair "$session")
      limit=12h
    elif [ -n "$INSTRUCTIONS" ]; then
      text+=$'\n\n'"$INSTRUCTIONS"
    fi
  elif [ -e "$session/handoff" ]; then
    text=$(cat "$session/handoff")$'\n\n'"$text"
  fi
  headline=${text%%$'\n'*}
  headline=${headline%%. *}
  if summary=$(subject=$(cat "$session/subject" 2>/dev/null || true) && export KINTSUGI_SUBJECT="$subject" && cd "$AGENT_DIRECTORY" && export BOARD_SESSION="$session" && export BOARD_FROM=agent && printf '%s' "$text" | timeout "$limit" "${command[@]}"); then
    summary=${summary:-The agent finished without a summary.}
  else
    agent_stopped=1
    summary="$NO_AGENT The agent stopped with an error."$'\n\n'"$summary"
    if [ -e "$session/protocol" ] || [ -e "$session/handoff" ]; then
      failed=("$session" "")
    fi
    task=$(notify_as "${failed[0]}" ask "$NO_AGENT ${headline:0:180}" <<<"$text"$'\n\n'"The agent stopped with an error at $(date '+%H:%M on %B %-d'). To see why: journalctl -u $SERVICE_NAME. ${failed[1]}") || status=$?
  fi
  if [ -e "$session/protocol" ]; then
    finish_protocol "$session" "$text" "$summary"
    if [ "$agent_stopped" = 1 ] && [ -z "$task" ]; then
      rm -f "$session/handoff"
    fi
  elif [ "$agent_stopped" = 0 ] || [ -z "$task" ]; then
    rm -f "$session/handoff"
  fi
  rm -f "${prompts[@]}"
  echo "$summary"
  add_to_history "$session" "${headline:0:180}" "$summary"
  if [ "$status" != 0 ] && [ "$status" != "$ONLY_FALLBACK" ]; then
    if [ -n "$task" ]; then
      echo "kintsugi-repair-sessions: task $task was created for $session, but the person was not notified" >&2
    else
      echo "kintsugi-repair-sessions: no task could be created for $session's failed repair, and the person was not notified" >&2
    fi
    return 1
  fi
}

handle() {
  exec 9>>"$1/lock"
  flock -n 9 || return 0
  collect_replies "$1" 9>&-
  if [ -d "$1" ]; then
    run_agent "$1" 9>&-
  fi
}

POLL_SECONDS=${POLL_SECONDS:-15}
mkdir -p "$REPAIR_DIR"
cd "$REPAIR_DIR"
until [ "$SECONDS" -ge 3600 ] && [ -z "$(jobs -rp)" ]; do
  for session in ses_kintsugi_*/; do
    [ -d "$session" ] || continue
    handle "${session%/}" &
  done
  sleep "$POLL_SECONDS"
done
