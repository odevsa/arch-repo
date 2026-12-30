#!/usr/bin/env bash
# Shared by scripts/*. Always run from the repository root.

PACKAGES_DIR="packages"
OUTPUT_DIR="public"
CACHE_DIR=".cache"
REPO_NAME="odevsa"

die() {
  echo "Error: $*" >&2
  exit 1
}

require_package() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9._+-]*$ ]] || die "Invalid package name '$1'."
  [ -f "$PACKAGES_DIR/$1/PKGBUILD" ] || die "Package '$1' not found in $PACKAGES_DIR/."
}

# Every package with a PKGBUILD that is not listed in packages/.ignore
active_packages() {
  local FILE NAME
  for FILE in "$PACKAGES_DIR"/*/PKGBUILD; do
    NAME=$(basename "$(dirname "$FILE")")
    grep -qxF -- "$NAME" "$PACKAGES_DIR/.ignore" 2>/dev/null || echo "$NAME"
  done
}
