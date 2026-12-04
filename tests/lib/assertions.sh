#!/usr/bin/env bash
# assertions.sh — which assertions a fixture gets, read from its suite's table.
#
# Sourced, not run. Each suite that runs some assertions on some fixtures only
# keeps a table, tests/<suite>/assertions.txt, one entry per line:
#
#   <fixture>  <key>  [<value>]
#
# The fixture is the file name without `.tex'. The key names an assertion or
# a value one needs; the value is the rest of the line, spaces and all. A key
# may repeat for a fixture, and its values then come back in table order. `#'
# starts a comment line; blank lines are skipped.
#
# WHY A TABLE (#781, TD26)
#
# The runners used to choose assertions with `case "$base"' on the file name.
# Renaming a fixture then dropped its assertions without a word: the new name
# fell through to the `*)' arm, and the run stayed green. A table names each
# fixture exactly, and assertions_load refuses a table that names a fixture no
# longer on disk. So a rename fails the run until the table follows it, and
# once it does, the fixture keeps every assertion it had.
#
# THE CONTRACT
#
#   assertions_load <table> <fixture dir> <key>...
#       Reads the table. The keys are every key the suite knows. Returns 0, or
#       2 when the table cannot be trusted: unreadable or empty, a line with
#       no key, a key not in the list, or a fixture with no <dir>/<name>.tex.
#       Each problem is printed on stdout, so the run's log says which entry.
#   assertions_get <fixture> <key>
#       Prints each value of the key for the fixture, one per line. Returns 0
#       when the fixture has the key, 1 when it does not.
#   assertions_has <fixture> <key>
#       assertions_get without the output.
#   assertions_keys <fixture>
#       Prints the fixture's keys on one line, each once, in table order and
#       space-separated, for a `case' over several of them. Prints an empty
#       line for a fixture with none.
#
# Runs under the macOS /bin/bash 3.2 as well as modern bash: no associative
# arrays. tests/lint/run-assertion-tables.sh holds the controls.

assertions_entries=""

assertions_load() { # <table> <fixture dir> <key>...
  local table="$1" dir="$2" known entry name key value bad=0 line=0
  shift 2
  known=" $* "
  assertions_entries=""
  if [ ! -s "$table" ]; then
    echo "  UNREADABLE ASSERTION TABLE: $table is missing or empty"
    return 2
  fi
  while IFS= read -r entry || [ -n "$entry" ]; do
    line=$((line + 1))
    read -r name key value <<< "$entry"
    case "$name" in
      ''|'#'*) continue ;;
    esac
    if [ -z "$key" ]; then
      echo "  ASSERTION TABLE $table:$line: '$name' has no key"
      bad=1; continue
    fi
    case "$known" in
      *" $key "*) ;;
      *)
        echo "  ASSERTION TABLE $table:$line: unknown key '$key' for $name"
        bad=1; continue
        ;;
    esac
    if [ ! -f "$dir/$name.tex" ]; then
      echo "  ASSERTION TABLE $table:$line: no fixture $name.tex"
      echo "    (renamed or removed? Make the table follow the fixture.)"
      bad=1; continue
    fi
    assertions_entries="$assertions_entries$name	$key	$value
"
  done < "$table"
  [ "$bad" -eq 0 ] || return 2
  return 0
}

assertions_get() { # <fixture> <key>
  local name key value found=1
  while IFS='	' read -r name key value; do
    if [ "$name" = "$1" ] && [ "$key" = "$2" ]; then
      printf '%s\n' "$value"
      found=0
    fi
  done <<EOF
$assertions_entries
EOF
  return "$found"
}

assertions_has() { # <fixture> <key>
  assertions_get "$1" "$2" > /dev/null
}

assertions_keys() { # <fixture>
  local name key value keys=" "
  while IFS='	' read -r name key value; do
    [ "$name" = "$1" ] || continue
    case "$keys" in
      *" $key "*) ;;
      *) keys="$keys$key " ;;
    esac
  done <<EOF
$assertions_entries
EOF
  keys="${keys# }"
  printf '%s\n' "${keys% }"
}
