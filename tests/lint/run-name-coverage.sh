#!/usr/bin/env bash
# run-name-coverage.sh — every public name has a regression test (#694)
#
# A public name could land with no test, and no suite failed: the testing
# review of 2026-11-07 found the coverage by a one-off query, and nothing ran
# it again. run-manual-names.sh checks the manual against the Work; this lint
# checks the regression tests against the Work.
#
# WHAT IT ASSERTS
#
# Every public name defined in the Work appears in at least one regression
# test. The two sets, and why each is drawn where it is:
#
#   - A public name is a `CDossier' or `MakeCDossier' name (#265's policy),
#     with or without its backslash, outside a TeX comment in a `.sty' or
#     `.cls' file that manifest.txt lists under "The Work". It is the set
#     run-manual-names.sh's check (4) calls the names the Work defines, drawn
#     the same way, so the manual and the tests are held to one list. A name
#     the Work mentions only in a comment, such as one #242 made private, is
#     not public.
#   - A regression test is a tracked tests/regression/*.lvt, together with any
#     tests/regression/support/ file it \input's: the shared body
#     tokens-defaults.inc is part of the four tests that read it (#528), and an
#     include no test reads is part of none. A name counts as tested when it
#     appears there outside a TeX comment, so a test that only discusses a name
#     does not cover it.
#
# Appearing is the whole check. It cannot see whether the test asserts
# anything about the name, only that a test names it.
#
# THE LIST
#
# `run-name-coverage.sh --list' prints every name the lint checks, one per
# line with `tested' or `untested', and exits. It is the authoritative list of
# public names: #710's audit takes its rows from it.
#
# THE CONTROLS
#
# Each verdict runs against tests/lint/fixtures/namefixture-* through the same
# check_coverage function the assertion uses, so a lint that stopped detecting
# anything fails here.
#
# Requirements: bash, awk, git, grep, and sort. Run from anywhere. No TeX.
# Run under bash, not zsh, which does not word-split the name lists.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

# Counts that answer "could not check" apart from zero (#398).
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
fail=0

# public_names <file>... -- every public name in the files outside TeX
# comments, one per line, sorted and unique. A comment runs from the first
# unescaped `%' to the end of the line, so `\%' starts none; the comment
# stripping is run-manual-names.sh's work_defined_names, unchanged.
public_names() {
  [ "$#" -gt 0 ] || return 0
  cat -- "$@" | awk '
    {
      line = $0
      out = ""
      while (length(line) > 0) {
        i = index(line, "%")
        if (i == 0) { out = out line; break }
        slashes = 0
        j = i - 1
        while (j >= 1 && substr(line, j, 1) == "\\") { slashes++; j-- }
        if (slashes % 2 == 1) {
          out = out substr(line, 1, i)
          line = substr(line, i + 1)
          continue
        }
        out = out substr(line, 1, i - 1)
        break
      }
      print out
    }
  ' | awk '
    {
      line = $0
      while (match(line, /\\?(Make)?CDossier[A-Za-z]+/)) {
        name = substr(line, RSTART, RLENGTH)
        sub(/^\\/, "", name)
        print name
        line = substr(line, RSTART + RLENGTH)
      }
    }
  ' | sort -u
}

# check_coverage <defined> <tested> -- the two name lists are newline-separated
# strings. Prints one line per finding and returns 1 if there are any.
check_coverage() {
  local defined="$1" tested="$2" name bad=0
  local nl='
'
  for name in $defined; do
    case "$nl$tested$nl" in *"$nl$name$nl"*) continue ;; esac
    printf '  %-30s %-26s %s\n' "\\$name" "UNTESTED NAME" "no tests/regression/*.lvt names it outside a comment"; bad=1
  done
  return "$bad"
}

cd "$root" || exit 1

# The Work's .sty and .cls files, from the manifest; run-manual-names.sh's
# work_files parse.
work=()
for f in $(awk '
    /^The Work$/            { inwork = 1; next }
    /^Distributed with the/ { inwork = 0 }
    /^Not distributed$/     { inwork = 0 }
    inwork && $1 ~ /\.(sty|cls)$/ { print $1 }
  ' manifest.txt); do
  [ -f "$f" ] && work+=("$f")
done

# The regression tests, and the support files they \input.
tests=()
# --cached keeps the tracked files and --others adds the untracked ones, so a
# new file is checked before `git add`; without --cached the list would hold
# untracked files only (#745).
for f in $(git ls-files --cached --others --exclude-standard -- 'tests/regression/*.lvt'); do
  tests+=("$f")
done
for inc in $(git ls-files --cached --others --exclude-standard -- 'tests/regression/support/'); do
  if [ "${#tests[@]}" -gt 0 ] && \
     grep -qF -- "\\input{$(basename "$inc")}" "${tests[@]}"; then
    tests+=("$inc")
  fi
done

defined="$(public_names "${work[@]}")"
tested="$(public_names "${tests[@]}")"

if [ "${1:-}" = "--list" ]; then
  nl='
'
  for name in $defined; do
    case "$nl$tested$nl" in
      *"$nl$name$nl"*) printf '%s\ttested\n' "$name" ;;
      *) printf '%s\tuntested\n' "$name" ;;
    esac
  done
  exit 0
fi

echo "== ASSERTION: every public name appears in a regression test =="
if [ -z "$defined" ] || [ "${#tests[@]}" -eq 0 ]; then
  echo "  FAIL: found ${#work[@]} Work files and ${#tests[@]} tests, and no name or no test,"
  echo "  so nothing was checked."
  fail=1
elif out="$(check_coverage "$defined" "$tested")"; then
  total="$(text_count_lines "$defined" CDossier)" || total="?"
  echo "  $total public names in ${#work[@]} Work files, ${#tests[@]} test files: all tested"
  echo "  (--list prints them)"
else
  printf '%s\n' "$out"
  echo
  echo "  Assert each untested name in a tests/regression/*.lvt: see tests/README.md,"
  echo "  \"Name-coverage lint\"."
  fail=1
fi

echo
echo "== CONTROLS =="
fx="$here/fixtures"
fx_defined="$(public_names "$fx/namefixture-work.sty")"
fx_partial="$(public_names "$fx/namefixture-partial.lvt")"
fx_full="$(public_names "$fx/namefixture-partial.lvt" "$fx/namefixture-full.lvt")"
control() { # <label> <expect: OK|verdict> <tested>
  local label="$1" expect="$2" got
  got="$(check_coverage "$fx_defined" "$3")"
  if { [ "$expect" = OK ] && [ -z "$got" ]; } || \
     { [ "$expect" != OK ] && grep -qF -- "$expect" <<< "$got"; }; then
    printf '  %-28s %s as intended\n' "$label" "$expect"
  else
    printf '  %-28s FAILED: expected %s, got:\n' "$label" "$expect"
    printf '%s\n' "${got:-    (nothing)}" | sed 's/^/    /'
    fail=1
  fi
}
if [ "$(text_count_lines "$fx_defined" CDossier)" != 2 ]; then
  echo "  namefixture-work.sty should define two public names; got: $fx_defined"
  fail=1
fi
control "all tested"       OK              "$fx_full"
control "one name untested" "UNTESTED NAME" "$fx_partial"

echo
if [ "$fail" -eq 0 ]; then
  echo "NAME COVERAGE LINT PASSED"
else
  echo "NAME COVERAGE LINT FAILED"
fi
exit "$fail"
