#!/usr/bin/env bash
# Sourced by packages/*/update. Finds nothing by itself: each update script gets
# the upstream version (usually with github_release) and calls update_version.

fail() {
  echo "Error: $*" >&2
  exit 1
}

# Authenticate GitHub API calls (60 requests/hour per IP without a token).
# Uses GITHUB_TOKEN, GH_TOKEN or the gh CLI login; other hosts never get the token.
curl() {
  local ARG TOKEN=""
  for ARG in "$@"; do
    if [[ "$ARG" == https://api.github.com/* ]]; then
      TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
      if [ -z "$TOKEN" ]; then
        TOKEN=$(gh auth token 2>/dev/null || true)
      fi
      break
    fi
  done

  if [ -n "$TOKEN" ]; then
    command curl -K <(printf 'header = "Authorization: Bearer %s"\n' "$TOKEN") "$@"
  else
    command curl "$@"
  fi
}

# GET a page or API response. HTTP errors fail instead of returning the error page.
fetch() {
  curl -sSfL --compressed --retry 3 --connect-timeout 15 --max-time 60 "$@"
}

# github_release <owner/repo> [tag-suffix]
# Update to the latest release. A leading "v" and the optional suffix are removed.
github_release() {
  local RESPONSE TAG
  RESPONSE=$(fetch "https://api.github.com/repos/$1/releases/latest") || fail "cannot read the latest release of $1"
  TAG=$(printf '%s' "$RESPONSE" | jq -r '.tag_name // empty')
  TAG=${TAG#v}
  update_version "${TAG%"${2:-}"}"
}

# Read a plain scalar such as pkgver without executing the PKGBUILD
pkgbuild_get() {
  sed -n -E "s/^$2=[\"']?([^\"'#[:space:]]*).*/\1/p" "$1" | head -n1
}

# hash_sources <package-dir> <pkgver> <pkgbuild>: one sha256 per source, in order.
# Any failure is an error; it never falls back to SKIP.
hash_sources() {
  local DIRECTORY="$1" PACKAGE ENTRY URL FILE CACHE
  PACKAGE=$(basename "$DIRECTORY")
  CACHE=".cache/sources/$PACKAGE"
  rm -rf "${CACHE:?}"
  mkdir -p "$CACHE"

  local ENTRIES
  mapfile -t ENTRIES < <(awk '/^source=/{p=1} p{print} p && /\)/{exit}' "$DIRECTORY/PKGBUILD" | grep -o '"[^"]*"' | tr -d '"')
  [ "${#ENTRIES[@]}" -gt 0 ] || fail "no double-quoted entry in source=() of $PACKAGE"

  for ENTRY in "${ENTRIES[@]}"; do
    ENTRY=${ENTRY//\$\{pkgver\}/$2}
    ENTRY=${ENTRY//\$\{pkgbuild\}/$3}
    ENTRY=${ENTRY//\$\{pkgname\}/$PACKAGE}
    URL=${ENTRY#*::}

    if [[ "$URL" == https://* ]]; then
      [[ "$URL" != *'$'* ]] || fail "unknown variable in source URL: $URL"
      # Same name makepkg uses, so a build right after the update reuses the download
      FILE=${ENTRY%%::*}
      if [ "$FILE" = "$ENTRY" ] || [[ "$FILE" == *'$'* ]]; then
        FILE=${URL##*/}
      fi
      FILE="$CACHE/$(basename "$FILE")"
      curl -sSfL --retry 3 --connect-timeout 15 -o "$FILE" -- "$URL" || fail "download failed: $URL"
      [ -s "$FILE" ] || fail "empty download: $URL"
    elif [[ "$URL" == *://* ]]; then
      fail "source is not https: $URL"
    else
      FILE="$DIRECTORY/sources/$URL"
      [ -f "$FILE" ] || fail "missing local source: $FILE"
    fi

    sha256sum "$FILE" | cut -d' ' -f1
    if [ -n "${CI:-}" ]; then
      rm -rf "${CACHE:?}"
      mkdir -p "$CACHE"
    fi
  done
}

# write_pkgbuild <package-dir> <pkgver> <pkgbuild> <pkgrel>
# Everything is computed first; the PKGBUILD only changes if all of it worked.
write_pkgbuild() {
  local FILE="$1/PKGBUILD" HASHES LINE RESULT
  HASHES=$(hash_sources "$1" "$2" "$3") || exit 1
  LINE="sha256sums=($(printf '%s\n' "$HASHES" | sed "s/.*/'&'/" | paste -sd' '))"

  RESULT=$(awk -v ver="$2" -v build="$3" -v rel="$4" -v sums="$LINE" '
    skip { if ($0 ~ /\)/) skip = 0; next }
    /^pkgver=/ { print "pkgver=" ver; next }
    /^pkgrel=/ { print "pkgrel=" rel; next }
    /^pkgbuild=/ { print "pkgbuild=" build; next }
    /^sha256sums=\(/ { print sums; if ($0 !~ /\)/) skip = 1; next }
    { print }
  ' "$FILE") || exit 1
  [ -n "$RESULT" ] || fail "could not rewrite $FILE"
  printf '%s\n' "$RESULT" > "$FILE"
}

# update_version <pkgver> [pkgbuild]
update_version() {
  local LATEST_VERSION="${1:-}" LATEST_BUILD="${2:-}"
  local DIRECTORY FILE VERSION BUILD REL
  DIRECTORY="packages/$(basename "$(cd -- "$(dirname -- "$0")" && pwd)")"
  FILE="$DIRECTORY/PKGBUILD"

  # These values come from the network and end up in a file that bash executes
  [[ "$LATEST_VERSION" =~ ^[0-9][0-9A-Za-z._+]{0,63}$ ]] || fail "invalid upstream version: '${LATEST_VERSION:0:80}'"
  [[ "$LATEST_BUILD" =~ ^[0-9A-Za-z._]{0,64}$ ]] || fail "invalid upstream build: '${LATEST_BUILD:0:80}'"

  VERSION=$(pkgbuild_get "$FILE" pkgver)
  BUILD=$(pkgbuild_get "$FILE" pkgbuild)
  REL=$(pkgbuild_get "$FILE" pkgrel)
  if [ -n "$BUILD" ] && [ -z "$LATEST_BUILD" ]; then
    fail "upstream build not found (version $LATEST_VERSION)"
  fi

  if [ "$VERSION" != "$LATEST_VERSION" ]; then
    REL=1
  elif [ "$BUILD" != "$LATEST_BUILD" ]; then
    REL=$((REL + 1)) # same version, new content: pacman needs a new pkgrel
  else
    return 0
  fi

  write_pkgbuild "$DIRECTORY" "$LATEST_VERSION" "$LATEST_BUILD" "$REL"
  echo "Updated: $VERSION -> $LATEST_VERSION-$REL"
}
