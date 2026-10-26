#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
while IFS= read -r -d '' file; do /opt/homebrew/bin/luac -p "$file"; done < <(find 42 tests examples -type f -name '*.lua' -print0)
for spec in tests/*_spec.lua; do /opt/homebrew/bin/lua -e 'unpack=table.unpack' "$spec"; done
for spec in tests/*_spec.py; do python3 "$spec"; done
