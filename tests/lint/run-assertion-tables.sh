#!/usr/bin/env bash
# run-assertion-tables.sh — the committed controls for tests/lib/assertions.sh,
# and a check of every suite's assertion table.
#
# A runner chooses which assertions a fixture gets from its suite's table,
# tests/<suite>/assertions.txt (#781, TD26). The table is what keeps a rename
# from dropping assertions without a word, so each guard that makes a rename
# loud has a control here that goes red when the guard is disabled. Then each
# real table is loaded with the keys its runner passes, so a renamed fixture
# fails on the TeX-free lint runner, before any suite builds a page.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fails=0
scratch="$root/build/assertion-tables-selftest"
rm -rf "$scratch"
mkdir -p "$scratch/fixtures" || exit 1

# shellcheck source=tests/lib/assertions.sh
. "$root/tests/lib/assertions.sh"

touch "$scratch/fixtures/alpha.tex" "$scratch/fixtures/beta-two-page.tex"
table="$scratch/assertions.txt"

misses=0
expect() { # <want> <got> <what>
  [ "$1" = "$2" ] && return 0
  printf '  FAIL: %s\n    want: %s\n    got:  %s\n' "$3" "$1" "$2"
  misses=$((misses + 1))
}
expect_in() { # <needle> <text> <what>
  case "$2" in
    *"$1"*) return 0 ;;
  esac
  printf '  FAIL: %s\n    missing: %s\n' "$3" "$1"
  misses=$((misses + 1))
}
verdict() { # <control> <why it matters>
  if [ "$misses" -eq 0 ]; then
    printf '  ok: %s\n' "$1"
  else
    printf '  FAIL: %s\n        %s\n' "$1" "$2"
    fails=$((fails + 1))
  fi
  misses=0
}

load() { # <table text>: loads it, leaving the output in $out and status in $rc
  printf '%s\n' "$1" > "$table"
  out="$(assertions_load "$table" "$scratch/fixtures" two-page label 2>&1)"
  rc="$?"
  # The output went to a subshell; load again here for the lookups.
  assertions_load "$table" "$scratch/fixtures" two-page label > /dev/null 2>&1
}

printf '== assertion tables (tests/lib/assertions.sh) ==\n'

# Control 1: an entry for a fixture not on disk refuses the table, by line.
load '# a comment
alpha          label  Resume
beta-2page     two-page'
expect 2 "$rc" "status for a table naming a missing fixture"
expect_in "assertions.txt:3: no fixture beta-2page.tex" "$out" "the stale entry named"
verdict "a table naming a renamed fixture is refused" \
  "Without it a rename drops the fixture's assertions and the run stays green."

# Control 2: an unknown key refuses the table.
load 'alpha  two_page'
expect 2 "$rc" "status for an unknown key"
expect_in "unknown key 'two_page' for alpha" "$out" "the unknown key named"
verdict "a misspelt key is refused" \
  "A misspelt key would select no assertion, as a stale name would."

# Control 3: an entry with no key refuses the table.
load 'alpha'
expect 2 "$rc" "status for an entry with no key"
expect_in "'alpha' has no key" "$out" "the keyless entry named"
verdict "an entry with no key is refused" \
  "A fixture listed with nothing would read as covered."

# Control 4: a missing or empty table is refused, not read as no assertions.
rm -f "$table"
out="$(assertions_load "$table" "$scratch/fixtures" two-page 2>&1)"
rc="$?"
expect 2 "$rc" "status for a missing table"
expect_in "UNREADABLE ASSERTION TABLE" "$out" "the missing table named"
: > "$table"
out="$(assertions_load "$table" "$scratch/fixtures" two-page 2>&1)"
rc="$?"
expect 2 "$rc" "status for an empty table"
verdict "a missing or empty table is refused" \
  "With no table every fixture would lose every assertion at once."

# Control 5: lookups return what the table says, values whole and in order.
load 'alpha          label     Curriculum Vitae
alpha          label     Second  Value
alpha          two-page
beta-two-page  two-page'
expect 0 "$rc" "status for a good table"
expect "Curriculum Vitae
Second  Value" "$(assertions_get alpha label)" "alpha's labels, in table order"
assertions_has alpha two-page
expect 0 "$?" "alpha has two-page"
assertions_has beta-two-page label
expect 1 "$?" "beta-two-page has no label"
assertions_get beta-two-page label > /dev/null
expect 1 "$?" "assertions_get for an absent key"
expect "label two-page" "$(assertions_keys alpha)" "alpha's keys, each once"
expect "" "$(assertions_keys gamma)" "the keys of a fixture with none"
verdict "lookups return the table's entries and nothing else" \
  "A lookup that answered yes to everything would run every assertion on every fixture."

# Control 6: every suite's real table loads with the keys its runner passes.
# The keys are read from the runner's own assertions_load call, so a key
# added to one and not the other fails here too.
# A suite counts when it has a table or its runner loads one, so neither half
# can go missing unseen.
suites=0
for runner in "$root"/tests/*/run.sh; do
  suite="$(basename "$(dirname "$runner")")"
  [ -f "$root/tests/$suite/assertions.txt" ] \
    || grep '^assertions_load ' "$runner" > /dev/null || continue
  suites=$((suites + 1))
  # The call spans lines joined by `\'; the keys follow the two paths.
  call="$(sed -n '/^assertions_load /,/|| exit 2/p' "$runner" | tr '\\\n' '  ')"
  keys="${call#*\"\$here\" }"
  keys="${keys%%||*}"
  if [ "$keys" = "$call" ] || [ -z "${keys// /}" ]; then
    printf '  FAIL: no assertions_load call with keys in %s\n' "tests/$suite/run.sh"
    misses=$((misses + 1))
    continue
  fi
  # shellcheck disable=SC2086 # the keys are words on purpose
  out="$(assertions_load "$root/tests/$suite/assertions.txt" "$root/tests/$suite" $keys 2>&1)"
  rc="$?"
  [ "$rc" -eq 0 ] || printf '%s\n' "$out"
  expect 0 "$rc" "tests/$suite/assertions.txt loads"
done
[ "$suites" -gt 0 ] || expect "at least one suite" none "suites with an assertion table"
verdict "every suite's table names only fixtures and keys that exist" \
  "A stale entry here is a renamed fixture that has lost its assertions."

printf '\n'
if [ "$fails" -ne 0 ]; then
  printf 'assertion-tables: %d control(s) FAILED.\n' "$fails"
  exit 1
fi
printf 'assertion-tables: all controls passed.\n'
exit 0
