#!/usr/bin/env bash
set -eo pipefail
export HOME="$TMPDIR"
blood lint
blood test
mkdir -p "$PROTOCOL_OUT/libexec" "$PROTOCOL_OUT/share"
cp -r prompts scenarios fixes "$PROTOCOL_OUT/share/"
blood build --offline -o "$PROTOCOL_OUT/libexec/protocol"
makeWrapper "$PROTOCOL_OUT/libexec/protocol" "$PROTOCOL_OUT/bin/$PROTOCOL_NAME" \
  --set PROTOCOL_ROOT "$PROTOCOL_OUT/share" \
  --set PROTOCOL_VERSION "$PROTOCOL_VERSION"
