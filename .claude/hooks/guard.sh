#!/usr/bin/env bash
# PreToolUse hook. Exit code 2 blocks the call and shows the reason to the agent.
# It prevents mistakes; it is not a security boundary against a hostile command.
set -euo pipefail
INPUT=$(cat)
field() { jq -r "$1 // empty" <<< "$INPUT"; }
block() {
  echo "$1" >&2
  exit 2
}

if [ "$(field .tool_name)" = "Bash" ]; then
  COMMAND=$(field .tool_input.command)
  # Match at the start of a command, not inside an argument such as a grep pattern
  runs() { grep -qP -- "(^|[;&|(]|\bsudo\s)\s*(\w+=\S*\s+)*($1)" <<< "$COMMAND"; }
  if runs 'pacman\s+(-\w*U|--upgrade)|(just|make)\s+install\b|(\./|bash\s+)?scripts/install\b'; then
    block "Installing packages is up to the user. Give them the command instead."
  elif runs 'gh\s+release\s+(create|upload|edit|delete|delete-asset)\b|(\./|bash\s+)?scripts/release\s+publish\b'; then
    block "Only CI changes the published release."
  elif runs 'makepkg\b.*--skip(checksums|inte)'; then
    block "Do not skip integrity checks. Use \`just rehash <package>\`."
  fi
elif [[ "$(field .tool_input.file_path)" =~ /packages/[^/]+/PKGBUILD$ ]]; then
  TEXT=$(field '.tool_input | (.content // .new_string)')
  if grep -qzP '(?m)sums(_\w+)?\+?=\([^)]*\bSKIP\b|^\s*["\x27]?SKIP["\x27]?\s*\)?$' <<< "$TEXT"; then
    block "Never use SKIP. Run \`just rehash <package>\` to get the real hash."
  fi
fi
