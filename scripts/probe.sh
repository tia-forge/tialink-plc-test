#!/usr/bin/env bash
# Read-only TiaLink probe. Nothing is created, downloaded, or saved.
# Usage: TIALINK=http://host:8080 ./probe.sh
set -uo pipefail

BASE="${TIALINK:-http://127.0.0.1:8080}/api/v1"

get() {
  local path="$1"
  echo
  echo "=== GET ${BASE}${path}"
  if command -v python3 >/dev/null 2>&1; then
    curl -sS --max-time 15 "${BASE}${path}" | python3 -m json.tool 2>/dev/null || \
      curl -sS --max-time 15 "${BASE}${path}"
  else
    curl -sS --max-time 15 "${BASE}${path}"
  fi
}

get "/health"
get "/sim/status"
get "/sim/instances"
get "/devices"

echo
echo "Probe complete. No write calls were issued."
