#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$ROOT/demo/index.html"
elif command -v open >/dev/null 2>&1; then
  open "$ROOT/demo/index.html"
else
  echo "Abre en un navegador: $ROOT/demo/index.html" >&2
  exit 2
fi
