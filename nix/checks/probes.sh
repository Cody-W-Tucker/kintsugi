#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "$1" >&2
  exit 1
}

export HOME=$PWD RUNS=$PWD/runs
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t
touch "$RUNS"
mkdir readings bin
ln -s "$KIN_STUB" bin/kin

here() {
  local inner
  inner=$(sed -n 's/^.*PROBE=\(.*workarounds-to-act-on\).*$/\1/p' "$1" | tr -d "'\"")
  sed -e 's|/nix/store/[^:"]*-kin/bin|'"$PWD/bin|g" "$inner" >"$2-inner"
  sed -e "s|/var/lib/kintsugi/probes|$PWD/readings|g" -e "s|$inner|$PWD/$2-inner|g" "$1" >"$2"
  chmod +x "$2" "$2-inner"
}
here "$BEFORE" before
here "$AFTER" after

publish() {
  printf '%s' "$1" >upstream/found.json
  git -C upstream add .
  git -C upstream commit -qm next
}
ran() { [ "$(wc -l <"$RUNS")" = "$1" ] || fail "$2"; }
reads() { grep -q "^kintsugi_probe_reading{.*} $1\$" readings/*.prom || fail "the reading is not $1"; }
pin='[{"name":"pin","scope":"NixOS","hosts":["demo"],"act":["Remove the pin."]}]'

git init -q -b main upstream
publish '[]'
git clone -q upstream checkout

./before --if-due
reads 0
ran 1 "the first run was skipped"
publish "$pin"
./before --if-due
ran 1 "the probe ran again although nothing was updated"

./after --if-due 2>told
reads 1
ran 2 "an update did not run the probe"
grep -q '^Remove the pin\.$' told || fail "the removal steps were not shown"
[ "$(git -C checkout rev-list --count HEAD)" = 1 ] || fail "the checkout was moved"

publish '[]'
./after
reads 0
ran 3 "running the command by hand was skipped"

touch upstream/unreadable
publish "$pin"
./before --if-due
ran 4 "going back to another lock file did not run the probe"
reads 0
grep -q "^kintsugi_probe_success{.*} 0\$" readings/*.prom || fail "a failed run counted as a reading"
./before --if-due
ran 5 "a failed run was not tried again"

touch "${out:?}"
