#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXT="$ROOT/android/app/src/main/assets/extensions/rocket.rocket-hot-reload-1.0.0"
HELPER="$ROOT/scripts/rocket-hot-reload.sh"

echo "== Shell syntax =="
bash -n "$HELPER"

echo "== Extension JavaScript syntax =="
node --check "$EXT/extension.js"

echo "== Extension manifest JSON =="
python3 - "$EXT/package.json" <<'PY'
import json, pathlib, sys
manifest = json.loads(pathlib.Path(sys.argv[1]).read_text())
assert manifest["name"] == "rocket-hot-reload"
assert manifest["browser"] == "./extension.js"
commands = manifest["contributes"]["commands"]
ids = [item["command"] for item in commands]
assert len(ids) == len(set(ids)), "duplicate command IDs"
assert len(ids) >= 10, f"expected the full command set, got {len(ids)}"
print(f"valid manifest: {len(ids)} commands")
PY

echo "== Command wiring =="
for id in doctor adbDevices adbPair adbConnect hotswanSetup hotswanRun hotswanReload hotswanWatch ytlogRun ytlogReload; do
  grep -Fq "rocket.hotReload.$id" "$EXT/extension.js"
done
for action in doctor devices pair connect; do
  grep -Fq "  $action)" "$HELPER"
done
grep -Fq '  hotswan-run|hotswan-reload|hotswan-watch)' "$HELPER"
grep -Fq '  ytlog-run|ytlog-reload)' "$HELPER"

echo "== No MCP integration =="
if grep -RniE '(@modelcontextprotocol|mcp-server|mcp__|MCP server|MCP protocol)' "$EXT"; then
  echo "Unexpected MCP dependency or integration found." >&2
  exit 1
fi

echo "Rocket Hot Reload integration checks passed."
