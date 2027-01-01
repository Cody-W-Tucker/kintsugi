new_session() {
  echo "ses_kintsugi_$(date +%s%N)"
}

notify_as() {
  local session=$1
  shift
  BOARD_SESSION=$session BOARD_FROM="${BOARD_FROM:-escalation}" "$NOTIFY_COMMAND" "$@"
}

find_protocol() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9-]*$ ]] && [ -x "$PROTOCOLS_DIR/$1" ] || return 1
  echo "$PROTOCOLS_DIR/$1"
}

tell_agent() {
  local session=$REPAIR_DIR/$1 draft
  mkdir -p "$session"
  (
    exec 8>>"$session.lock"
    flock 8
    mkdir -p "$session"
    draft=$(mktemp "$session/draft-XXXXXX")
    printf '%s\n' "$2" >"$draft"
    mv "$draft" "$session/prompt-$(date +%s%N)"
  )
}

older_than_remind() {
  local cutoff
  [ -e "$1" ] || return 1
  cutoff=$(($(date +%s) - REMIND_SECONDS))
  [ -n "$(find "$1" -maxdepth 0 ! -newermt "@$cutoff" 2>/dev/null)" ]
}

duration_since() {
  local start seconds
  [ -n "$1" ] || return 0
  start=$(date -u -d "$1" +%s 2>/dev/null) || return 0
  seconds=$(($(date -u +%s) - start))
  [ "$seconds" -ge 0 ] || seconds=0
  if [ "$seconds" -ge 86400 ]; then
    echo "$((seconds / 86400))d"
  elif [ "$seconds" -ge 3600 ]; then
    echo "$((seconds / 3600))h"
  elif [ "$seconds" -ge 60 ]; then
    echo "$((seconds / 60))m"
  else
    echo "${seconds}s"
  fi
}

format_reading() {
  local raw=$1 formatted
  [[ "$raw" =~ ^-?[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$ ]] || return 1
  formatted=$(LC_ALL=C printf '%.2f' "$raw")
  if [[ "$formatted" == *.* ]]; then
    formatted=${formatted%0}
    formatted=${formatted%0}
    formatted=${formatted%.}
  fi
  if [ "$formatted" = "-0" ]; then
    formatted=0
  fi
  printf '%s' "$formatted"
}

problem_block() {
  local alert=$1 host=$2
  local summary kind value target type query runbook experience partOf activeAt duration formatted reading threatens
  local parts=()
  summary=$(jq -r '.annotations.summary // ""' <<<"$alert")
  kind=$(jq -r '.annotations.kind // ""' <<<"$alert")
  value=$(jq -r '.value // ""' <<<"$alert")
  target=$(jq -r '.annotations.target // ""' <<<"$alert")
  type=$(jq -r '.annotations.type // ""' <<<"$alert")
  query=$(jq -r '.annotations.query // ""' <<<"$alert")
  runbook=$(jq -r '.annotations.runbook // ""' <<<"$alert")
  experience=$(jq -r '.annotations.experience // ""' <<<"$alert")
  partOf=$(jq -r '.annotations.partOf // ""' <<<"$alert")
  activeAt=$(jq -r '.activeAt // ""' <<<"$alert")
  if [ -n "$summary" ]; then
    parts+=("$summary")
  fi
  if [ "$kind" = "objective" ] && [ -n "$target" ] && formatted=$(format_reading "$value"); then
    duration=$(duration_since "$activeAt")
    if [ -n "$type" ]; then
      reading="${type^}: ${formatted} on ${host}. Target: ${target}."
    else
      reading="Reading: ${formatted} on ${host}. Target: ${target}."
    fi
    if [ -n "$duration" ]; then
      reading+=" Off target for ${duration}."
    fi
    parts+=("$reading")
  fi
  if [ -n "$experience" ]; then
    threatens="This threatens: ${experience}"
    if [ -n "$partOf" ]; then
      threatens+=$'\n'"Part of: ${partOf}"
    fi
    parts+=("$threatens")
  fi
  if [ -n "$query" ]; then
    parts+=("Check it yourself: ${query}")
  fi
  if [ -n "$runbook" ]; then
    parts+=("For this problem: ${runbook}")
  fi
  local IFS=$'\n'
  printf '%s' "${parts[*]}"
}
