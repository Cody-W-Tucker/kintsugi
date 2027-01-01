#!/usr/bin/env bash
set -eo pipefail
mkdir -p "$BLOOD_OUT/bin"
tar -xzf "$BLOOD_ARCHIVE" -C "$BLOOD_OUT/bin"
