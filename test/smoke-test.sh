#!/bin/bash
# Smoke test: every line of tools.txt must be present, and if it carries a
# flag, executing the line must exit 0. Fails listing exactly what is wrong.
set -euo pipefail
TOOLS="$(dirname "$0")/tools.txt"

missing=()
failed=()
while read -r line; do
  case "$line" in ""|\#*) continue ;; esac
  tool="${line%% *}"
  if ! command -v "$tool" >/dev/null 2>&1; then
    missing+=("$line")
    continue
  fi
  if [ "$tool" != "$line" ]; then
    # shellcheck disable=SC2086  # tools.txt lines are controlled single words
    if ! $line >/dev/null 2>&1; then
      failed+=("$line")
    fi
  fi
done < "$TOOLS"

status=0
if [ "${#missing[@]}" -gt 0 ]; then
  echo "FAIL: missing binaries:"; printf '  %s\n' "${missing[@]}"; status=1
fi
if [ "${#failed[@]}" -gt 0 ]; then
  echo "FAIL: invocation did not exit 0:"; printf '  %s\n' "${failed[@]}"; status=1
fi
if [ "$status" -eq 0 ]; then
  echo "smoke OK: $(grep -cvE '^(#|$)' "$TOOLS") tools checked"
fi
exit "$status"
