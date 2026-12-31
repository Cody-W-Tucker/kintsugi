work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git -C "$CONFIGURATION" fetch --quiet origin HEAD
latest=$(git -C "$CONFIGURATION" rev-parse FETCH_HEAD)
git clone --quiet --shared --no-checkout "$CONFIGURATION" "$work/configuration"
git -C "$work/configuration" checkout --quiet --detach "$latest"
found=$(cd "$work/configuration" && kin workarounds --test --json)

mkdir -p "$REPAIR_DIR"
given='[]'
for list in "$REPAIR_DIR"/ses_kintsugi_*/workarounds.json; do
  [ -e "$list" ] || continue
  given=$(jq -c --slurpfile more "$list" '. + $more[0]' <<<"$given")
done
new=$(jq -c --argjson given "$given" 'map(select([.name, .scope] as $key | any($given[]; [.name, .scope] == $key) | not))' <<<"$found")
count=$(jq length <<<"$new")
if [ "$count" = 0 ]; then
  echo "Nothing new for an agent. To act on: $(jq length <<<"$found"), all already given to one."
  exit 0
fi

message=$(jq -r '"Workarounds to review or remove: \(map(.name) | unique | join(", ")).\n\n" + (map("## \(.name) (\(.hosts | join(", ")), \(.scope))\n\n" + (.act | join("\n\n"))) | join("\n\n"))' <<<"$new")
message+=$'\n\n'"$WORKAROUND_INSTRUCTIONS"
if [ -n "$INSTRUCTIONS" ]; then
  message+=$'\n\n'"$INSTRUCTIONS"
fi

session=$(new_session)
mkdir -p "$REPAIR_DIR/$session"
jq -c 'map({name, scope})' <<<"$new" >"$REPAIR_DIR/$session/workarounds.json"
tell_agent "$session" "$message"
echo "Gave an agent $count to act on, in $session."
