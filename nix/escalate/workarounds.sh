work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git -C "$CONFIGURATION" fetch --quiet origin HEAD
latest=$(git -C "$CONFIGURATION" rev-parse FETCH_HEAD)
git clone --quiet --shared --no-checkout "$CONFIGURATION" "$work/configuration"
git -C "$work/configuration" checkout --quiet --detach "$latest"
found=$(cd "$work/configuration" && kin workarounds --test --json)

jq -r '.[] | "## \(.name) (\(.hosts | join(", ")), \(.scope))\n\n\(.act | join("\n\n"))\n"' <<<"$found" >&2
jq length <<<"$found"
