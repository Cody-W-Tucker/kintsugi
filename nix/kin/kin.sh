usage() {
  cat <<'EOF'
Usage: kin coverage [--changed]
       kin needs [NAME]
       kin workarounds [--test [--json]]

Compare what runs on each machine with what people rely on it for.

A component is something a host has because someone outside the project uses
it: a service a phone reaches, a package a person runs, a timer. A need covers
it when it says why it is there, in a kintsugi.needs entry. Every NixOS host
of the flake and its Home Manager users are read from evaluation.

`coverage` lists each host's uncovered components, which no need explains, and
the needs with a missing component, which the host no longer has, and the
unwatched needs, which have no objective or alert of their own.

`coverage --changed` compares every host with the merge base of the upstream
branch, when .nix files or flake.lock changed since it: it lists the uncovered
components the change adds, and the needs it leaves with a missing component.
Only the person knows why a component is there, so ask them about each one.

`needs` prints every host's needs as a tree: each need with its experience,
the components that serve it on each host, and its parts beneath it. NAME
shows one need and its parts.

`workarounds` lists every host's kintsugi.workarounds entries by review date,
measured against today, with the need each one keeps, and gives the removal
steps for each one that is past its review date or no longer needed. `--test`
also builds and runs each workaround's probe, which can take minutes. `--json`
prints only the entries to act on (past their review date, no longer needed on
any host, or whose test could not tell), for a script, and exits 1 when any
host's entries could not be read.

The others are reports: they always exit 0.
EOF
}

refuse() {
  usage >&2
  exit 2
}

command=${1-}
argument=${2-}
case $command in
  -h | --help | help)
    usage
    exit 0
    ;;
  coverage)
    [ "$#" -le 2 ] || refuse
    case $argument in
      -h | --help)
        usage
        exit 0
        ;;
      --changed) ;;
      *) [ "$#" -eq 1 ] || refuse ;;
    esac
    ;;
  needs)
    [ "$#" -le 2 ] || refuse
    case $argument in
      -h | --help)
        usage
        exit 0
        ;;
      -*) refuse ;;
    esac
    ;;
  workarounds)
    [ "$#" -le 2 ] || [ "${*:2}" = "--test --json" ] || refuse
    case $argument in
      -h | --help)
        usage
        exit 0
        ;;
      --test) ;;
      *) [ "$#" -eq 1 ] || refuse ;;
    esac
    ;;
  *) refuse ;;
esac

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
cd "$root"
printed=0

flake_hosts() {
  local out err
  err=$(mktemp)
  if out=$(nix eval --option warn-dirty false --json "$1#nixosConfigurations" --apply builtins.attrNames 2>"$err"); then
    rm -f "$err"
    jq -r '.[]' <<<"$out"
  elif grep -Eq "does not provide attribute .*'nixosConfigurations'" "$err"; then
    rm -f "$err"
  else
    rm -f "$err"
    return 1
  fi
}

host_components() {
  local ref=$1 host=$2 src
  src=$(nix flake metadata --option warn-dirty false --json "$ref" 2>/dev/null | jq -r '.path // empty') || return 1
  [ -n "$src" ] || return 1
  nix eval --option warn-dirty false --json "$ref#nixosConfigurations.\"$host\"" \
    --apply "($(cat "$KIN_COVERAGE_NIX")) \"$src\""
}

host_workarounds() {
  nix eval --option warn-dirty false --json "$1#nixosConfigurations.\"$2\"" --apply "$(cat "$KIN_WORKAROUNDS_NIX")"
}

uncovered_components() {
  jq -r '.uncovered[] | "\(.component)\t\(.at | join(", "))"'
}

missing_components() {
  jq -r '.missing[] | "\(.need)\t\(.component)"'
}

unwatched_needs() {
  jq -r '.needs[] | select(.watched | not) | "\(.name)\t\(.experience)"'
}

all_components() {
  jq -r '.names[]?'
}

heading() {
  [ "$printed" -eq 0 ] || echo
  printed=1
  printf '%s\n' "$1"
}

reason() {
  local line option
  line=$(grep -E '(^|[[:space:]])error: .' "$1" 2>/dev/null | tail -n 1 | sed 's/^[[:space:]]*//' | cut -c1-300 || true)
  option=$(sed -n 's/.*while evaluating the option `\(.*\)'"'"':.*/\1/p' "$1" 2>/dev/null | tail -n 1 || true)
  printf '%s' "${line:-nix printed no error}${option:+ (reading $option)}"
}

coverage() {
  local list host result count err unwatched
  if [ ! -f flake.nix ]; then
    heading "No NixOS hosts, so no components to show."
    return 0
  fi
  if ! list=$(flake_hosts "$root"); then
    heading "The flake does not evaluate, so its hosts and components are unknown. nix eval .#nixosConfigurations shows why."
    return 0
  fi
  if [ -z "$list" ]; then
    heading "No NixOS hosts, so no components to show."
    return 0
  fi
  err=$(mktemp)
  while IFS= read -r host; do
    if ! result=$(host_components "$root" "$host" 2>"$err"); then
      heading "The components and needs of $host could not be read, though it may still build: $(reason "$err")"
      continue
    fi
    count=$(jq '.components' <<<"$result")
    heading "$host: $count components, $(jq '.uncovered | length' <<<"$result") uncovered, which no need explains:"
    uncovered_components <<<"$result" | awk -F '\t' '{ printf "  %s (%s)\n", $1, $2 }'
    if [ "$(jq '.missing | length' <<<"$result")" -gt 0 ]; then
      heading "$host: needs with a missing component. Name what serves each one now, or delete the need:"
      missing_components <<<"$result" | awk -F '\t' '{ printf "  `%s` names %s\n", $1, $2 }'
    fi
    unwatched=$(unwatched_needs <<<"$result")
    if [ -n "$unwatched" ]; then
      heading "$host: $(jq '.needs | length' <<<"$result") needs, $(wc -l <<<"$unwatched") unwatched, with no objective or alert of their own:"
      awk -F '\t' '{ printf "  %s: %s\n", $1, $2 }' <<<"$unwatched"
    fi
  done <<<"$list"
  rm -f "$err"
}

tree() {
  local top=$1 list host out tmp err
  if [ ! -f flake.nix ]; then
    echo "No NixOS hosts, so no needs to show."
    return 0
  fi
  if ! list=$(flake_hosts "$root"); then
    echo "The flake does not evaluate, so no needs to show. nix eval .#nixosConfigurations shows why."
    return 0
  fi
  if [ -z "$list" ]; then
    echo "No NixOS hosts, so no needs to show."
    return 0
  fi
  tmp=$(mktemp)
  err=$(mktemp)
  while IFS= read -r host; do
    if ! out=$(host_components "$root" "$host" 2>"$err"); then
      heading "The components and needs of $host could not be read, though it may still build: $(reason "$err")"
      continue
    fi
    jq --arg host "$host" '[.needs[] | . + {host: $host}]' <<<"$out" >>"$tmp" || true
  done <<<"$list"
  jq -rs --arg top "$top" -f "$KIN_NEEDS_TREE" "$tmp"
  rm -f "$tmp" "$err"
}

probe_status() {
  local host=$1 attribute=$2 program=$3 home status=0
  probe_build_failed=0
  nix build --option warn-dirty false --no-link "$root#nixosConfigurations.\"$host\".$attribute" >&2 || {
    probe_build_failed=1
    return 1
  }
  home=$(mktemp -d)
  (cd "$home" && HOME=$home timeout 600 "$program" >&2) || status=$?
  rm -rf "$home"
  return "$status"
}

unreadable() {
  if [ "$json" = true ]; then
    echo "$1" >&2
    return 1
  fi
  echo "$1"
}

workarounds() {
  local tested=$1 json=$2 list host out all err name attribute program status text fixed='[]' unclear='[]'
  if [ ! -f flake.nix ]; then
    unreadable "No NixOS hosts, so no workarounds to show."
    return
  fi
  if ! list=$(flake_hosts "$root"); then
    unreadable "The flake does not evaluate, so its workarounds are unknown. nix eval .#nixosConfigurations shows why."
    return
  fi
  if [ -z "$list" ]; then
    unreadable "No NixOS hosts, so no workarounds to show."
    return
  fi
  all=$(mktemp)
  err=$(mktemp)
  while IFS= read -r host; do
    if ! out=$(host_workarounds "$root" "$host" 2>"$err"); then
      text="The workarounds of $host could not be read, though it may still build: $(reason "$err")"
      if [ "$json" = true ]; then
        echo "$text" >&2
        rm -f "$all" "$err"
        return 1
      fi
      heading "$text"
      continue
    fi
    jq --arg host "$host" 'map(. + {host: $host})' <<<"$out" >>"$all"
  done <<<"$list"
  if [ "$tested" = true ]; then
    while IFS=$'\t' read -r name scope host attribute program; do
      status=0
      probe_build_failed=0
      probe_status "$host" "$attribute" "$program" </dev/null 2>"$err" || status=$?
      text=""
      if [ "$probe_build_failed" = 1 ]; then
        text="$name: its test does not build: $(reason "$err")"
      else
        case $status in
          0) ;;
          1) fixed=$(jq -c --arg name "$name" --arg host "$host" --arg attr "$attribute" --arg program "$program" '. + [[$name, $host, $attr, $program]]' <<<"$fixed") ;;
          *) text="$name: its test failed with status $status before it could tell" ;;
        esac
      fi
      if [ -n "$text" ]; then
        unclear=$(jq -c --arg name "$name" --arg scope "$scope" --arg text "$text" '. + [{$name, $scope, $text}]' <<<"$unclear")
      fi
    done < <(jq -rs 'add // [] | map(select(.probe != null)) | unique_by([.name, .scope, .host, .probe.attr, .probe.program])[] | [.name, .scope, .host, .probe.attr, .probe.program] | @tsv' "$all")
  fi
  out=$(jq -rs --arg today "$(date +%F)" --argjson fixed "$fixed" --argjson tested "$tested" --argjson unclear "$unclear" --argjson json "$json" -f "$KIN_WORKAROUNDS_LIST" "$all") || return 1
  if [ "$json" = true ]; then
    printf '%s\n' "$out"
  elif [ -s "$all" ]; then
    heading "$out"
  fi
  if [ "$json" = false ] && [ "$unclear" != "[]" ]; then
    heading "Tests that could not tell whether the workaround is still needed. Fix the test: exit 0 means it still breaks, 1 means it no longer does."
    jq -r '.[] | "  " + .text' <<<"$unclear"
  fi
  rm -f "$all" "$err"
}

upstream_base() {
  local branch
  branch=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
  git merge-base HEAD "$branch" 2>/dev/null || git rev-parse -q --verify HEAD 2>/dev/null
}

changed() {
  local base baseref list host key base_json state work fresh missing
  local base_hosts_cache base_list base_ok unread
  [ -f flake.nix ] || return 0
  base=$(upstream_base) || return 0
  [ -n "$(git diff "$base" --name-only -- '*.nix' flake.lock)" ] || [ -n "$(git ls-files --others --exclude-standard -- '*.nix' flake.lock)" ] || return 0

  if ! list=$(flake_hosts "$root"); then
    heading "Could not compare components with the base, so nothing is listed: the current flake does not evaluate. nix eval .#nixosConfigurations shows why."
    return 0
  fi
  [ -n "$list" ] || return 0

  baseref="git+file://$root?rev=$base"
  state=${XDG_STATE_HOME:-$HOME/.local/state}/kintsugi/coverage/$(basename "$KIN_COVERAGE_NIX" | cut -c1-12)-$(printf '%s' "$root" | sha256sum | cut -c1-16)
  mkdir -p "$state"
  work=$(mktemp -d)
  base_hosts_cache="$state/$base-hosts.list"
  base_list=""
  base_ok=1
  if [ -e "$base_hosts_cache" ]; then
    base_list=$(cat "$base_hosts_cache")
  elif ! git cat-file -e "$base^{commit}" 2>/dev/null; then
    base_ok=0
  elif ! git cat-file -e "$base:flake.nix" 2>/dev/null; then
    base_list=""
  elif base_list=$(flake_hosts "$baseref"); then
    printf '%s' "$base_list" >"$state/$base-hosts.tmp"
    mv "$state/$base-hosts.tmp" "$base_hosts_cache"
  else
    base_ok=0
  fi

  if [ "$base_ok" -eq 0 ]; then
    rm -rf "$work"
    heading "Could not compare ${list//$'\n'/, } with the base, so nothing is listed: the base flake does not evaluate. nix eval \"$baseref#nixosConfigurations\" shows why."
    return 0
  fi

  while IFS= read -r host; do
    key=$(printf '%s' "$host" | sha256sum | cut -c1-16)
    { host_components "$root" "$host" >"$work/$key.json" 2>"$work/$key.err" || rm -f "$work/$key.json"; } &
    if grep -Fxq -- "$host" <<<"$base_list" && [ ! -s "$state/$base-$key.json" ]; then
      {
        if host_components "$baseref" "$host" >"$state/$base-$key.tmp" 2>"$work/$key.base-err"; then
          mv "$state/$base-$key.tmp" "$state/$base-$key.json"
        else
          rm -f "$state/$base-$key.tmp"
        fi
      } &
    fi
  done <<<"$list"
  wait

  printf '{"components":0,"uncovered":[],"missing":[],"names":[]}' >"$work/empty.json"
  unread=""
  while IFS= read -r host; do
    key=$(printf '%s' "$host" | sha256sum | cut -c1-16)
    if [ ! -s "$work/$key.json" ]; then
      unread+="  $host, current version: $(reason "$work/$key.err")"$'\n'
      continue
    fi
    if grep -Fxq -- "$host" <<<"$base_list"; then
      base_json="$state/$base-$key.json"
      if [ ! -s "$base_json" ]; then
        unread+="  $host, base version: $(reason "$work/$key.base-err")"$'\n'
        continue
      fi
    else
      base_json="$work/empty.json"
    fi
    comm -13 <(all_components <"$base_json" | sort -u) <(all_components <"$work/$key.json" | sort -u) >"$work/$key.added" || true
    if [ -s "$work/$key.added" ]; then
      awk -F '\t' -v host="$host" 'FILENAME == ARGV[1] { added[$1] = 1; next } ($1 in added) { printf "  %s: %s (%s)\n", host, $1, $2 }' \
        "$work/$key.added" <(uncovered_components <"$work/$key.json") >>"$work/fresh"
    fi
    awk -F '\t' -v host="$host" 'FILENAME == ARGV[1] { seen[$0] = 1; next } !($0 in seen) { printf "  %s: `%s` named %s\n", host, $1, $2 }' \
      <(missing_components <"$base_json") <(missing_components <"$work/$key.json") >>"$work/missing"
  done <<<"$list"
  fresh=$(cat "$work/fresh" 2>/dev/null || true)
  missing=$(cat "$work/missing" 2>/dev/null || true)
  rm -rf "$work"

  if [ -n "$unread" ]; then
    heading "Could not compare these hosts with the base, so their components are not listed. Reading a host's components and needs failed, though the host may still build:"
    printf '%s' "$unread"
  fi
  if [ -n "$fresh" ]; then
    heading "Uncovered components this change adds, which no need explains. Nothing in the project uses them, so their reason lives outside the code. Where someone relies on one and the reason is not obvious, declare the need in kintsugi.needs beside the code that serves it; otherwise leave it:"
    printf '%s\n' "$fresh"
  fi
  if [ -n "$missing" ]; then
    heading "Needs this change leaves with a missing component, which the host does not have. Name what serves each one now in its servedBy, or delete the need if nobody relies on it anymore:"
    printf '%s\n' "$missing"
  fi
}

case $command in
  needs) tree "$argument" ;;
  workarounds)
    if [ "${3-}" = --json ]; then
      workarounds true true || exit 1
    elif [ "$argument" = --test ]; then
      workarounds true false
    else
      workarounds false false
    fi
    ;;
  coverage)
    if [ "$argument" = --changed ]; then
      changed
    else
      coverage
    fi
    ;;
esac
exit 0
