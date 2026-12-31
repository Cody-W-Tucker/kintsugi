trusted_labels='def trusted_labels:
  (.host // "" | test("\\A[a-z0-9][a-z0-9-]*\\z"))
  and (.alertname // "none" | test("\\A[a-z0-9][a-z0-9-]*\\z"))
  and all(.[]; test("\\A[A-Za-z0-9:_.@/\\\\-]{0,255}\\z"));
def normalize:
  if (.host // "") == "" then . + {host: $host} else . end;'

query() {
  local response checked rejected
  response=$(curl -fsS --max-time 30 --get --data-urlencode "query=$1" "$PROMETHEUS_API/query") || return 1
  checked=$(jq -c --arg host "$HOST_NAME" "$trusted_labels"'
    [ .data.result[].metric | normalize ] as $all |
    [ $all[] | select(trusted_labels) ] as $valid |
    { valid: $valid, rejected: (($all | length) - ($valid | length)) }
  ' <<<"$response") || return 1
  rejected=$(jq -r .rejected <<<"$checked")
  if [ "$rejected" -gt 0 ]; then
    echo "kintsugi-escalate-alerts: ignored $rejected query result(s) with untrusted labels" >&2
  fi
  jq -c '.valid[]' <<<"$checked"
}

directory_for() {
  jq -r '"\(.host)/\(.alertname)"' <<<"$1" | tr '\n' -
  jq -cS . <<<"$1" | sha256sum | cut -c1-16
}

question_waiting() {
  local tasks open
  tasks=$(notify_as "$1" asked) || return 0
  open=$(jq -c 'select(.state == "open" and (.quiet | not))' <<<"$tasks") || return 0
  [ -n "$open" ]
}

used_up_agent_tries() {
  local problem=$1 host=$2
  [ ! -e "$problem/handed-to-agent" ] && { [ -e "$problem.left-to-person" ] ||
    [ "$(find "$host" -maxdepth 1 -path "$problem.agent-try-*" -printf . | wc -c)" -ge "$MAX_TRIES" ]; }
}

close_reminder() {
  local problem=${1%/}
  if [ -s "$problem/told-person" ]; then
    notify_as "$(cat "$problem.session")" "done" "$(cat "$problem/told-person")" || return 1
  fi
}

close_monitoring_problem() {
  local problem
  problem=$(directory_for "$(jq -nc --arg host "$HOST_NAME" '{alertname: "monitoring", host: $host}')")
  if [ -d "$problem" ] && close_reminder "$problem"; then
    rm -rf -- "$problem"
  fi
}

forget_recovered_problems() {
  local steadily_reporting_hosts recent_problems host problem
  if steadily_reporting_hosts=$(query 'count_over_time(node_load1[10m]) >= 9' | jq -r .host) &&
    recent_problems=$(query 'last_over_time(ALERTS[10m])' | jq -c 'del(.__name__, .alertstate)' |
      while read -r labels; do directory_for "$labels"; done); then
    for host in $steadily_reporting_hosts; do
      for problem in "$host"/*/; do
        if [ -d "$problem" ] && ! grep -qxF -- "${problem%/}" <<<"$recent_problems" &&
          close_reminder "$problem"; then
          rm -rf -- "$problem"
        fi
      done
    done
  fi
}

session_for() {
  if [ ! -s "$1.session" ]; then
    new_session >"$1.session"
  fi
  cat "$1.session"
}

agent_busy_on() {
  local session prompts
  for session in "$1"/*.session; do
    if [ -s "$session" ]; then
      prompts=("$REPAIR_DIR/$(cat "$session")"/prompt-*)
      if [ -e "${prompts[0]}" ]; then
        return 0
      fi
    fi
  done
  return 1
}

prune_unused_sessions() {
  local file
  while IFS= read -r -d '' file; do
    if [ ! -d "${file%.session}" ] && older_than_remind "$file"; then
      rm -f -- "$file"
    fi
  done < <(find . -name '*.session' ! -name '*.left-to-person.session' -print0)
}

prune_old_tries() {
  local now cutoff file mtime
  now=$(date +%s)
  cutoff=$((now - REMIND_SECONDS))
  while IFS= read -r -d '' file; do
    mtime=$(stat -c %Y -- "$file" 2>/dev/null) || continue
    if [ "$mtime" -lt "$cutoff" ]; then
      rm -f -- "$file"
    fi
  done < <(find . -name '*.agent-try-*' -print0)
}

mkdir -p "$ESCALATE_STATE_DIR"
cd "$ESCALATE_STATE_DIR"
prune_old_tries
prune_unused_sessions
if raw=$(curl -fsS --max-time 30 --retry 5 --retry-delay 60 --retry-all-errors "$PROMETHEUS_API/alerts") &&
  checked=$(jq -c --arg host "$HOST_NAME" "$trusted_labels"'
    [ .data.alerts[] | select(.state == "firing") |
      .labels = ((.labels // {}) | normalize) ] as $all |
    [ $all[] | select(.labels | trusted_labels) ] as $valid |
    { valid: $valid, rejected: (($all | length) - ($valid | length)) }
  ' <<<"$raw"); then
  rejected=$(jq -r .rejected <<<"$checked")
  if [ "$rejected" -gt 0 ]; then
    echo "kintsugi-escalate-alerts: ignored $rejected firing alert(s) with untrusted labels" >&2
  fi
  firing=$(jq -c '.valid' <<<"$checked")
  close_monitoring_problem
  forget_recovered_problems
else
  firing=$(jq -nc --arg host "$HOST_NAME" --arg summary "$MONITORING_DOWN" \
    '[{labels: {alertname: "monitoring", host: $host}, annotations: {summary: $summary}}]')
fi

status=0
for host in $(jq -r '[.[].labels.host] | unique[]' <<<"$firing"); do
  mkdir -p "$host"
  while read -r alert; do
    problem=$(directory_for "$(jq -c .labels <<<"$alert")")
    session=$(session_for "$problem")
    if [ ! -d "$problem" ]; then
      closing_session=$session
      [ -s "$problem.left-to-person.session" ] && closing_session=$(cat "$problem.left-to-person.session")
      if older_than_remind "$problem.left-to-person" &&
        { [ ! -s "$problem.left-to-person" ] || notify_as "$closing_session" "done" "$(cat "$problem.left-to-person")"; }; then
        rm -f -- "$problem.left-to-person" "$problem.left-to-person.session"
      fi
      mkdir "$problem"
    fi
    footer=$ANSWER_GOES_TO_AGENT
    if [ "$(jq -r '.annotations.notifyOnly // ""' <<<"$alert")" = true ]; then
      if [ -e "$problem/told-person" ]; then
        continue
      fi
      record=$problem/told-person
      headline=""
      footer=$NO_AGENT_SENT
    elif [ -e "$problem/handed-to-agent" ]; then
      if ! older_than_remind "$problem/handed-to-agent" ||
        { [ -e "$problem/told-person" ] && ! older_than_remind "$problem/told-person"; } ||
        question_waiting "$session"; then
        continue
      fi
      record=$problem/told-person
      headline=$STILL_BROKEN
    elif used_up_agent_tries "$problem" "$host"; then
      record=$problem.left-to-person
      if { [ -e "$record" ] && ! older_than_remind "$record"; } ||
        question_waiting "$session"; then
        continue
      fi
      headline=$NEEDS_PERSON
    else
      record=""
    fi

    block=$(problem_block "$alert" "$host")
    summary=$(jq -r '.annotations.summary // ""' <<<"$alert")

    if [ -n "$record" ]; then
      sent=0
      title="${headline:+$headline }${summary%%. *}"
      details=$(printf '%s\n\nChecked on %s. %s' "$block" "$(date '+%B %-d')" "$footer")
      reminder=$(notify_as "$session" ask "${title:0:180}" <<<"$details") || sent=$?
      if [ -n "$reminder" ]; then
        echo "$reminder" >"$record"
        if [ "$record" = "$problem.left-to-person" ]; then
          printf '%s\n' "$session" >"$record.session"
        fi
        touch "$problem.session"
      elif [ "$sent" = 0 ] || [ "$sent" = "$ONLY_FALLBACK" ]; then
        touch "$record" "$problem.session"
      fi
      if [ "$sent" != 0 ] && [ "$sent" != "$ONLY_FALLBACK" ]; then
        status=1
      fi
      continue
    fi

    if agent_busy_on "$host"; then
      continue
    fi
    if [ -n "$INSTRUCTIONS" ]; then
      block+=$'\n\n'"$INSTRUCTIONS"
    fi
    tell_agent "$session" "$block"
    touch "$problem.session" "$problem/handed-to-agent" "$problem.agent-try-$(date +%s)"
  done < <(jq -c --arg host "$host" 'map(select(.labels.host == $host)) | sort_by(.activeAt // "")[]' <<<"$firing")
done
exit "$status"
