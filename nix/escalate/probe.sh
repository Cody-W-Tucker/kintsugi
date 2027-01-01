record=$PROBE_DIR/$UNIT.prom

last() {
  [ -e "$record" ] || return 0
  sed -n "s/^kintsugi_probe_$1{[^}]*} //p" "$record"
}

due() {
  local ran
  ran=$(last last_run_seconds)
  [ -n "$ran" ] && [ "$(last success)" = 1 ] || return 0
  if [ -n "$ON_CHANGE" ]; then
    if grep -qxF "# ran for $ON_CHANGE" "$record"; then
      return 1
    fi
    return 0
  fi
  [ $(($(date +%s) - ran)) -ge $((INTERVAL_SECONDS - TICK_SECONDS / 2)) ]
}

exec 9>"$PROBE_DIR/$UNIT.lock"
if [ "${1-}" = --if-due ]; then
  flock -n 9 || exit 0
  if ! due; then
    exit 0
  fi
else
  flock 9
fi

status=0
reading=$(timeout "$TIMEOUT_SECONDS" "$PROBE" 9>&- </dev/null) || status=$?
success=1
if [ "$status" != 0 ]; then
  echo "Could not tell: the check ended with status $status." >&2
  success=0
elif [ -z "$reading" ]; then
  echo "No activity to measure."
elif [[ "$reading" =~ ^-?[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$ ]]; then
  echo "Reading: $reading. Target: $TARGET."
else
  echo "Could not tell: the check must print one number, or nothing when there was no activity." >&2
  success=0
fi
if [ "$success" = 0 ]; then
  reading=$(last reading)
fi

draft=$(mktemp "$PROBE_DIR/.draft-XXXXXX")
{
  if [ -n "$ON_CHANGE" ]; then
    echo "# ran for $ON_CHANGE"
  fi
  if [ -n "$reading" ]; then
    echo "kintsugi_probe_reading{$LABELS} $reading"
  fi
  echo "kintsugi_probe_success{$LABELS} $success"
  echo "kintsugi_probe_last_run_seconds{$LABELS} $(date +%s)"
} >"$draft"
chmod 644 "$draft"
mv "$draft" "$record"
