#!/usr/bin/env bash
# run-runner-listing.sh — every lint runner is run by the full local run (#781)
#
# A lint runner that no target runs is a lint that never fails: it passes
# every `make check' and every CI run by not being there. Nothing asserted
# this before #781, item TD23.
#
# WHAT IT ASSERTS
#
# Every `tests/lint/run-*.sh' on disk appears, as a whole word, in what
# `make -n check-serial' prints. `check-serial' runs every target in
# CHECK_TARGETS, the list `make check' dispatches too, so a runner named only
# in a target outside that list, or only in a Makefile comment, counts as not
# run. The dry run executes nothing and needs no TeX.
#
# The runners are read from the directory, not from `git ls-files', so a new
# runner fails this lint before its first commit, which is when it is most
# easily forgotten.
#
# THE CONTROLS
#
# A check that finds nothing missing reads the same as one that cannot see. So
# the controls run the same `unlisted' function over inputs whose verdict is
# known:
#
#   1. a scratch copy of the runner names plus a planted `run-planted-control.sh'
#      against the real dry run: exactly the planted runner is reported;
#   2. the real runners against the real dry run with one runner's path deleted:
#      that runner is reported;
#   3. the real runners against a dry run that names one runner only as the
#      prefix of a longer word (`run-section-sign.sh.orig'): it is reported;
#   4. an empty runner directory: no runner is found, which the assertion treats
#      as a failure rather than as a pass.
#
# Requirements: bash, make, awk, sed. Run from anywhere. No process
# substitution is used, because some sandboxed environments deny /dev/fd (#392).
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fail=0

# dry_run -- what `make -n check-serial' prints, from a make that inherits
# nothing from an enclosing make (MAKEFLAGS would carry a jobserver, and -k or
# -n, into this one).
dry_run() {
  env -u MAKEFLAGS -u MFLAGS -u MAKELEVEL \
    make --no-print-directory -n -C "$root" check-serial 2>&1
}

# unlisted <runner dir> <dry-run text> -- the name of every run-*.sh in the
# directory whose path tests/lint/<name> is not a whole word of the text, one
# per line. A word is a run of the characters a path here can hold.
unlisted() {
  local dir="$1" text="$2" f names=""
  for f in "$dir"/run.sh "$dir"/run-*.sh; do
    [ -e "$f" ] || continue
    names="$names${f##*/}
"
  done
  # The text reaches awk through the environment: BSD awk rejects a newline in
  # a -v assignment, and a dry run has many.
  printf '%s' "$names" | DRY_RUN="$text" awk '
    BEGIN {
      n = split(ENVIRON["DRY_RUN"], words, /[^A-Za-z0-9._\/-]+/)
      for (i = 1; i <= n; i++) seen[words[i]] = 1
    }
    NF && !(("tests/lint/" $0) in seen) { print }'
}

# count <runner dir> -- how many run-*.sh the directory holds.
count() {
  local f n=0
  for f in "$1"/run.sh "$1"/run-*.sh; do [ -e "$f" ] && n=$((n + 1)); done
  printf '%s\n' "$n"
}

text="$(dry_run)"
status=$?

echo "== ASSERTION: make check-serial runs tests/lint/run.sh and every run-*.sh =="
found="$(count "$here")"
if [ "$status" -ne 0 ]; then
  printf '%s\n' "$text" | sed 's/^/  /'
  echo "  FAIL: \`make -n check-serial' exited $status, so nothing was compared."
  fail=1
elif [ "$found" -eq 0 ]; then
  echo "  FAIL: no lint runner was found in tests/lint, so nothing was compared."
  fail=1
else
  missing="$(unlisted "$here" "$text")"
  if [ -n "$missing" ]; then
    printf '%s\n' "$missing" | sed 's|^|  tests/lint/|'
    echo
    echo "  No target that \`make check' runs calls the runner(s) above. Add each"
    echo "  to LINTS in the Makefile, or to the target that owns it if it"
    echo "  needs TeX."
    fail=1
  else
    echo "  none missing ($found runners)"
  fi
fi

echo
echo "== CONTROLS =="
scratch="$(mktemp -d "${TMPDIR:-/tmp}/runner-listing.XXXXXX")" || {
  echo "  FAIL: could not create a scratch directory."
  exit 1
}
trap 'rm -rf "$scratch"' EXIT

control() { # <label> <expected output> <got>
  if [ "$3" = "$2" ]; then
    printf '  %-40s reported %s as intended\n' "$1" "${2:-nothing}"
  else
    printf '  %-40s FAILED: expected %s, got %s\n' "$1" "${2:-nothing}" "${3:-nothing}"
    fail=1
  fi
}

# The controls start from the runners the real dry run does list, so a runner
# the assertion above reports does not turn a control red as well.
mkdir -p "$scratch/listed" "$scratch/planted" "$scratch/empty"
sample=""
for f in "$here"/run.sh "$here"/run-*.sh; do
  case "
${missing:-}
" in
    *"
${f##*/}
"*) ;;
    *)
      : > "$scratch/listed/${f##*/}"; : > "$scratch/planted/${f##*/}"
      case "${f##*/}" in run-*) [ -n "$sample" ] || sample="${f##*/}" ;; esac
      ;;
  esac
done
: > "$scratch/planted/run-planted-control.sh"
control "1 planted runner, real dry run" run-planted-control.sh \
  "$(unlisted "$scratch/planted" "$text")"

control "2 one runner deleted from the dry run" "$sample" \
  "$(unlisted "$scratch/listed" "$(printf '%s' "$text" | sed "s#tests/lint/$sample##g")")"
control "2 run.sh deleted from the dry run" run.sh \
  "$(unlisted "$scratch/listed" "$(printf '%s' "$text" | sed 's#tests/lint/run\.sh##g')")"

control "3 runner named only as a prefix" "$sample" \
  "$(unlisted "$scratch/listed" "$(printf '%s' "$text" | sed "s#tests/lint/$sample#&.orig#g")")"

control "4 empty runner directory, count" 0 "$(count "$scratch/empty")"

echo
if [ "$fail" -eq 0 ]; then
  echo "RUNNER LISTING LINT PASSED"
else
  echo "RUNNER LISTING LINT FAILED"
fi
exit "$fail"
