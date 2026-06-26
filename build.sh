#!/usr/bin/env bash
# Build machin-share into one native binary. Needs machin v0.76.0+ (multipart/form-data
# support) and a C compiler — no zig, no Node.
set -euo pipefail
cd "$(dirname "$0")"
MACHIN="${MACHIN:-machin}"
"$MACHIN" encode src/machweb.src src/share.src > share.mfl
"$MACHIN" build share.mfl -o machin-share
echo "built ./machin-share"
