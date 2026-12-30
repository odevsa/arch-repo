#!/usr/bin/env bash
# PostToolUse hook: check a package right after one of its files is edited.
set -euo pipefail
FILE=$(jq -r '.tool_input.file_path // empty')
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}"
[[ "$FILE" == "$PWD"/packages/*/* ]] || exit 0
PACKAGE="${FILE#"$PWD"/packages/}"
PACKAGE="${PACKAGE%%/*}"

# A new package gets its update script after the PKGBUILD; wait until both exist
[ -f "packages/$PACKAGE/PKGBUILD" ] && [ -f "packages/$PACKAGE/update" ] || exit 0
if ! OUTPUT=$(scripts/check all "$PACKAGE" 2>&1); then
  echo "$OUTPUT" >&2
  exit 2
fi
