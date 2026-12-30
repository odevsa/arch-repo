#!/usr/bin/env bash
# Static PKGBUILD reader. Never executes the file.
#
# `bash --pretty-print` parses the script without running it and prints it in a
# canonical layout (comments gone, function braces alone at column 0), so layout
# tricks cannot hide top-level code from the reader.
#
# pkgbuild_read <file> fills:
#   PB_VARS[name]   value; array items are separated by newlines
#   PB_COUNTS[name] number of items, for arrays
#   PB_FUNCS[name]  function body
#   PB_NAMES, PB_FUNC_NAMES   names in file order
#   PB_ERRORS       everything that is not a plain assignment or a function

declare -gA PB_VARS PB_FUNCS PB_COUNTS
declare -ga PB_NAMES PB_FUNC_NAMES PB_ERRORS

# Pieces of a shell word
_PB_SINGLE="^'([^']*)'"
_PB_DOUBLE='^"(([^"\\]|\\.)*)"'
_PB_ESCAPE='^\\(.)'
_PB_PLAIN='^[^][:space:]\"'"'"';()<>|&`]+|^]+'
_PB_EXPANSION='\$(\{[A-Za-z_][A-Za-z0-9_]*(\[[@*0-9]+\]|[#%/:^,][^`$@{}]*)?\}|[A-Za-z_][A-Za-z0-9_]*)'

# Fail if the text has anything beyond $name and simple ${name...}
_pb_plain_text() {
  local TEXT="$1"
  while [[ "$TEXT" =~ \\. ]]; do TEXT=${TEXT/"${BASH_REMATCH[0]}"/}; done
  while [[ "$TEXT" =~ $_PB_EXPANSION ]]; do TEXT=${TEXT/"${BASH_REMATCH[0]}"/}; done
  [[ "$TEXT" != *'$'* && "$TEXT" != *'`'* ]]
}

# Read one word from the start of PB_REST. Sets PB_WORD (unquoted) and advances PB_REST.
_pb_word() {
  local START="$PB_REST" PART
  PB_WORD=""
  while [ -n "$PB_REST" ]; do
    if [[ "$PB_REST" =~ $_PB_SINGLE ]]; then
      PB_WORD+="${BASH_REMATCH[1]}"
    elif [[ "$PB_REST" =~ $_PB_DOUBLE ]]; then
      PART="${BASH_REMATCH[1]}"
      PB_REST=${PB_REST:${#BASH_REMATCH[0]}}
      _pb_plain_text "$PART" || PB_ERRORS+=("command or complex expansion in a value: ${PART:0:80}")
      while [[ "$PART" =~ ^([^\\]*)\\(.)(.*)$ ]]; do
        PB_WORD+="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
        PART="${BASH_REMATCH[3]}"
      done
      PB_WORD+="$PART"
      continue
    elif [[ "$PB_REST" =~ $_PB_ESCAPE ]]; then
      PB_WORD+="${BASH_REMATCH[1]}"
    elif [[ "$PB_REST" =~ $_PB_PLAIN ]]; then
      PART="${BASH_REMATCH[0]}"
      PB_REST=${PB_REST:${#PART}}
      _pb_plain_text "$PART" || PB_ERRORS+=("command or complex expansion in a value: ${START:0:80}")
      PB_WORD+="$PART"
      continue
    else
      break
    fi
    PB_REST=${PB_REST:${#BASH_REMATCH[0]}}
  done
}

_pb_space() { PB_REST="${PB_REST#"${PB_REST%%[![:space:]]*}"}"; }

# Read an assignment from the start of PB_REST; return 1 if it is anything else
_pb_assignment() {
  local NAME APPEND VALUE="" COUNT=0
  [[ "$PB_REST" =~ ^([A-Za-z_][A-Za-z0-9_]*)(\+?)= ]] || return 1
  NAME="${BASH_REMATCH[1]}" APPEND="${BASH_REMATCH[2]}"
  PB_REST=${PB_REST:${#BASH_REMATCH[0]}}

  if [ "${PB_REST:0:1}" = "(" ]; then
    PB_REST=${PB_REST:1}
    while :; do
      _pb_space
      case "${PB_REST:0:1}" in
        ")") PB_REST=${PB_REST:1}; break ;;
        "#") [[ "$PB_REST" == *$'\n'* ]] || return 1; PB_REST=${PB_REST#*$'\n'}; continue ;;
      esac
      local BEFORE=${#PB_REST}
      _pb_word
      [ "${#PB_REST}" -lt "$BEFORE" ] || return 1
      if [ "$COUNT" -gt 0 ]; then VALUE+=$'\n'; fi
      VALUE+="$PB_WORD"
      COUNT=$((COUNT + 1))
    done
  else
    _pb_word
    VALUE="$PB_WORD"
  fi

  # `a=1 command` runs the command, so nothing may follow on the same line
  [[ "${PB_REST%%$'\n'*}" =~ ^[[:space:]]*(\;.*)?$ ]] || return 1
  if [ -z "${PB_VARS[$NAME]+x}" ]; then
    PB_NAMES+=("$NAME")
  elif [ -n "$APPEND" ]; then
    VALUE="${PB_VARS[$NAME]}"$'\n'"$VALUE"
  fi
  PB_VARS[$NAME]="$VALUE"
  if [ -z "$APPEND" ]; then PB_COUNTS[$NAME]=0; fi
  PB_COUNTS[$NAME]=$((${PB_COUNTS[$NAME]:-0} + COUNT))
}

pkgbuild_read() {
  local TEXT LINE NAME BODY HEADER
  PB_VARS=() PB_FUNCS=() PB_COUNTS=() PB_NAMES=() PB_FUNC_NAMES=() PB_ERRORS=()
  if ! TEXT=$(env -u BASH_ENV bash --norc --pretty-print "$1" 2>&1); then
    PB_ERRORS+=("not valid bash: ${TEXT:0:200}")
    return 0
  fi

  PB_REST="$TEXT"
  HEADER='^(function )?([A-Za-z0-9_.+-]+) \(\) *'$'\n''\{ *'$'\n'
  while :; do
    while [[ "$PB_REST" =~ ^[[:space:]\;]+ ]]; do PB_REST=${PB_REST:${#BASH_REMATCH[0]}}; done
    [ -n "$PB_REST" ] || break

    if [[ "$PB_REST" =~ $HEADER ]]; then
      NAME="${BASH_REMATCH[2]}" BODY=""
      PB_REST=${PB_REST:${#BASH_REMATCH[0]}}
      while :; do
        LINE=${PB_REST%%$'\n'*}
        if [[ "$PB_REST" == *$'\n'* ]]; then PB_REST=${PB_REST#*$'\n'}; else PB_REST=""; fi
        if [[ "$LINE" =~ ^\}[\ \;]*$ ]]; then break; fi
        BODY+="$LINE"$'\n'
        if [ -z "$PB_REST" ]; then
          PB_ERRORS+=("unsupported end of function $NAME()")
          break
        fi
      done
      if [ -n "${PB_FUNCS[$NAME]+x}" ]; then PB_ERRORS+=("function $NAME() is defined twice"); fi
      PB_FUNC_NAMES+=("$NAME")
      PB_FUNCS[$NAME]="${PB_FUNCS[$NAME]:-}$BODY"
      continue
    fi

    LINE=${PB_REST%%$'\n'*}
    TEXT="$PB_REST"
    if ! _pb_assignment; then
      PB_ERRORS+=("code outside functions: ${LINE:0:100}")
      PB_REST=${TEXT:${#LINE}}
    fi
  done
}

# Replace $name and ${name} with the values that were read
pkgbuild_expand() {
  local TEXT="$1" OUT NAME MATCH ROUND
  for ROUND in 1 2 3 4 5; do
    OUT=""
    while [[ "$TEXT" =~ \$(\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*)) ]]; do
      MATCH="${BASH_REMATCH[0]}" NAME="${BASH_REMATCH[2]}${BASH_REMATCH[3]}"
      OUT+="${TEXT%%"$MATCH"*}"
      TEXT="${TEXT#*"$MATCH"}"
      if [ -n "${PB_VARS[$NAME]+x}" ]; then OUT+="${PB_VARS[$NAME]%%$'\n'*}"; else OUT+="$MATCH"; fi
    done
    OUT+="$TEXT"
    TEXT="$OUT"
  done
  printf '%s' "$OUT"
}

# pkgbuild_array <name> <destination array>: expanded items
pkgbuild_array() {
  local -n _DEST="$2"
  local ITEM
  _DEST=()
  if [ -z "${PB_VARS[$1]:-}" ] && [ "${PB_COUNTS[$1]:-0}" -eq 0 ]; then return 0; fi
  while IFS= read -r ITEM; do
    _DEST+=("$(pkgbuild_expand "$ITEM")")
  done <<< "${PB_VARS[$1]}"
}

# pkgver-pkgrel, with the epoch if there is one
pkgbuild_version() {
  printf '%s%s-%s' "${PB_VARS[epoch]:+${PB_VARS[epoch]}:}" "${PB_VARS[pkgver]:-}" "${PB_VARS[pkgrel]:-}"
}
