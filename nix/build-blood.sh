#!/usr/bin/env bash
set -eo pipefail
export HOME="$TMPDIR"
blood lint --dead --offline
blood test
mkdir -p "$KINTSUGI_OUT/bin"
blood build --offline -o "$KINTSUGI_OUT/bin/kintsugi"
