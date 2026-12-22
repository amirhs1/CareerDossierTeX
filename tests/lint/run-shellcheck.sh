#!/usr/bin/env bash
# run-shellcheck.sh — static analysis of the shell harness (#469)
#
# Runs shellcheck over every `*.sh` under tests/ and the commit-msg hook.
#
# The threshold is `-S warning`. `-S error` would miss SC2318, a `local` whose
# later assignments read the variable being declared, and SC2034, a variable set
# and never read, which is how a mistyped counter shows.
#
# A clean run prints nothing from shellcheck: every finding is fixed, or
# suppressed at its own line with a reason. A file-level `disable` would switch
# the check off for code not yet written.
#
# `-x` follows sourced files. The harness sources its libraries through
# variables, so each such line carries a `# shellcheck source=` directive naming
# the file relative to the repository root, and this runs from there.
#
# Requirements: bash, find, and shellcheck. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

echo "== shellcheck (the shell harness under tests/, and .githooks/commit-msg) =="

# A check that could not be performed is not a check that passed.
if ! command -v shellcheck > /dev/null 2>&1; then
  echo "  shellcheck NOT FOUND"
  echo "    -> this lint is the only static check over the shell under tests/,"
  echo "       and skipping it would report a clean harness having read none"
  echo "       of it. Install it (macOS: brew install shellcheck; Debian and"
  echo "       Ubuntu: apt-get install shellcheck) or run this where it exists."
  echo
  echo "SHELLCHECK LINT FAILED"
  exit 1
fi

# The tool adds checks between releases, so the version is part of what a result
# means.
echo "  $(shellcheck --version | awk '/^version:/ { print "shellcheck " $2 }')"

cd "$root" || exit 1

# The commit-msg hook is shell too, but has no `.sh` suffix to match.
fail=0
scripts="$(find tests -name '*.sh')"
if [ -z "$scripts" ]; then
  echo "  NO SCRIPT FOUND under tests/, so the harness was not checked"
  fail=1
elif printf '%s\n' "$scripts" .githooks/commit-msg | tr '\n' '\0' \
     | xargs -0 shellcheck -x -S warning; then
  echo "  no findings in $(printf '%s\n' "$scripts" | wc -l | tr -d ' ') scripts and the hook"
else
  fail=1
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "SHELLCHECK LINT PASSED"
else
  echo "SHELLCHECK LINT FAILED"
fi
exit "$fail"
