#!/usr/bin/env bash
# update-baselines.sh — regenerate the committed baselines a pattern selects,
# and name the ones this platform cannot regenerate.
#
#   tests/update-baselines.sh <pattern>      (make update-baselines FIXTURE=<pattern>)
#
# WHAT THIS IS
#
# The one entry point for a deliberate baseline regeneration (#781, TD15).
# Before it there were three spellings: `l3build save <name>`, a runner's
# `--update [pattern]`, and the bibliography runner's positional `--update`.
# This script runs each of them over what the pattern selects; the suites
# still own how their baselines are written.
#
# The pattern means what it means everywhere in tests/: a shell glob matched
# anywhere in a fixture's name, so `resume` selects every name containing it
# and `'*'` selects everything. It is required. A regeneration rewrites only
# the baselines the change was meant to move (tests/README.md, "Baselines are
# load-bearing"), so selecting everything has to be asked for.
#
# WHAT IT CANNOT DO EVERYWHERE
#
# Three kinds of baseline need something only some platforms have:
#
#   *.pdfkit.txt   extraction, tagging   macOS, with osascript (PDFKit)
#   *.mupdf.txt    tagging               mutool
#   *.tlg          regression            l3build
#
# A run that cannot write one leaves the committed file as it was. That file
# then describes the output before the change, and the suites compare against
# it on the platform that can read it: a PDFKit baseline left stale on Linux
# fails the next macOS run. So the script lists every selected baseline it
# left alone, by name, before it exits; a regeneration that skipped half the
# baselines says so rather than looking complete.
#
# WHAT IT DOES NOT DO
#
# Judge the result. Every rewritten baseline must be read, or its diff, before
# it is committed; the closing lines print the diff's summary for that reason.
#
# WHERE IT RUNS
#
# macOS /bin/bash 3.2 as well as modern bash. tests/lint/run-update-baselines.sh
# drives it over stub runners and needs no TeX.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"

pattern="${1:-}"
if [ -z "$pattern" ]; then
  echo "update-baselines: a pattern is required, so that a regeneration rewrites"
  echo "  only what it was meant to move. Select everything with FIXTURE='*'."
  exit 2
fi

selects() { # <name>: 0 when the pattern selects the name
  # The pattern is a glob on purpose, as in every runner, so it stays unquoted.
  # shellcheck disable=SC2254
  case "$1" in
    *$pattern*) return 0 ;;
  esac
  return 1
}

# What this platform can write, decided as the runners decide it.
have_pdfkit=0
if [ "$(uname -s)" = Darwin ] && command -v osascript > /dev/null 2>&1; then
  have_pdfkit=1
fi
have_mutool=0
command -v mutool > /dev/null 2>&1 && have_mutool=1
have_l3build=0
command -v l3build > /dev/null 2>&1 && have_l3build=1

selected_any=0
failed=""
left=""       # one "<file>|<reason>" per line: the baselines left as committed

leave() { # <file relative to the root> <reason>
  [ -f "$root/$1" ] || return 0
  left="$left$1|$2
"
}

# Regression: one .tlg per .lvt, saved by l3build.
tests=()
for lvt in "$root"/tests/regression/*.lvt; do
  [ -f "$lvt" ] || continue
  name="$(basename "$lvt" .lvt)"
  selects "$name" && tests+=("$name")
done
if [ "${#tests[@]}" -gt 0 ]; then
  selected_any=1
  echo "== regression: ${#tests[@]} test(s) =="
  if [ "$have_l3build" -eq 1 ]; then
    (cd "$root" && l3build save "${tests[@]}") || failed="$failed regression"
  else
    for name in "${tests[@]}"; do
      leave "tests/regression/$name.tlg" "no l3build"
    done
  fi
fi

# A runner's own selection, read from its --list: the names it would update.
# Exit 1 with nothing printed is "no fixture matches"; anything else is an error.
listed() { # <runner>
  local out rc
  out="$("$1" --list "$pattern" 2>&1)"
  rc="$?"
  case "$rc" in
    0) printf '%s\n' "$out" ;;
    1) return 1 ;;
    *) printf '%s\n' "$out" >&2; return 2 ;;
  esac
}

for suite in extraction tagging; do
  runner="$root/tests/$suite/run.sh"
  names="$(listed "$runner")"
  case "$?" in
    0) ;;
    1) continue ;;
    *) failed="$failed $suite"; continue ;;
  esac
  selected_any=1
  count=0
  while IFS= read -r name; do
    [ -n "$name" ] && count=$((count + 1))
  done <<EOF
$names
EOF
  echo
  echo "== $suite: $count fixture(s) =="
  "$runner" --update "$pattern" || failed="$failed $suite"
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    [ "$have_pdfkit" -eq 1 ] \
      || leave "tests/$suite/$name.pdfkit.txt" "PDFKit needs macOS with osascript"
    [ "$have_mutool" -eq 1 ] \
      || leave "tests/$suite/$name.mupdf.txt" "no mutool"
  done <<EOF
$names
EOF
done

# Bibliography: one extraction baseline, and a runner that takes no pattern.
if selects cv-bibliography; then
  selected_any=1
  echo
  echo "== bibliography: cv-bibliography =="
  "$root/tests/bibliography/run.sh" --update || failed="$failed bibliography"
fi

echo
if [ "$selected_any" -eq 0 ]; then
  echo "update-baselines: '$pattern' selects no baseline in any suite."
  exit 1
fi

if [ -n "$left" ]; then
  echo "NOT REGENERATED on $(uname -s): these stay as committed."
  printf '%s' "$left" | while IFS='|' read -r file reason; do
    printf '  %s  (%s)\n' "$file" "$reason"
  done
  echo "  Regenerate them where the tool exists, or the suites that read"
  echo "  them will fail there."
else
  echo "Every selected baseline was regenerated on this platform."
fi

if git -C "$root" rev-parse --git-dir > /dev/null 2>&1; then
  echo
  echo "Changed files under tests/ (read each baseline's diff before committing it):"
  git -C "$root" status --short -- tests | sed 's/^/  /'
fi

if [ -n "$failed" ]; then
  echo
  echo "update-baselines: FAILED in:$failed"
  exit 1
fi
exit 0
