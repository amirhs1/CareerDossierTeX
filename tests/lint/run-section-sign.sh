#!/usr/bin/env bash
# run-section-sign.sh — no SECTION SIGN in tracked files (#520)
#
# `CONTRIBUTING.md`, "Documentation heading convention", says a cross-reference
# names its heading rather than numbering it. This asserts that no tracked file
# contains U+00A7. The ban is on the character, with no exception list. It says
# nothing about LaTeX's own `\section` commands, which do not contain it.
#
# The pattern is built from bytes with `printf`, so this file does not match
# itself and the assertion covers the whole repository.
#
# Control 1 writes the byte sequence to a scratch file and runs `scan`, the
# function the assertion uses, over it: a search that finds nothing must be
# shown to be able to find something.
#
# Requirements: bash and git. Run from anywhere. No TeX.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fail=0

# U+00A7 in UTF-8, never written literally: the header says why.
sign="$(printf '\302\247')"

# A `printf` that did not emit two bytes would give every search below a wrong
# pattern and report a clean tree. Length is in bytes, so LC_ALL=C.
sign_bytes="$(LC_ALL=C printf '%s' "$sign" | wc -c | tr -d ' ')"
if [ "$sign_bytes" != "2" ]; then
  echo "FAIL: the U+00A7 pattern is $sign_bytes bytes, expected 2."
  echo "      Every search below would be over the wrong pattern."
  exit 1
fi

# scan <git-grep-arg>... -- the one search the assertion and the control run.
# -F, because a byte-range ERE does not match bytes under ugrep.
scan() {
  git -C "$root" grep -n -F -e "$sign" "$@"
}

echo "== ASSERTION: no tracked file contains U+00A7 =="
hits="$(scan -- . || true)"
if [ -n "$hits" ]; then
  echo "$hits" | sed 's/^/  /'
  echo
  echo "  Each line above carries U+00A7. Cite the heading instead:"
  echo '    `tests/README.md`, "Coverage expectations"'
  echo "  See CONTRIBUTING.md, \"The section sign is banned outright\"."
  fail=1
else
  echo "  none"
fi

echo
echo "== CONTROL 1: the search still finds the character it bans =="
scratch="$root/build/section-sign-selftest"
rm -rf "$scratch"
mkdir -p "$scratch"
printf 'a %s b\n' "$sign" > "$scratch/positive.txt"
if scan --no-index -- "$scratch/positive.txt" > /dev/null 2>&1; then
  echo "  OK: the pattern matches a planted occurrence."
else
  echo "  FAIL: the pattern did not match a planted occurrence, so the"
  echo "        assertion above reports nothing whether or not the tree is"
  echo "        clean."
  fail=1
fi
rm -rf "$scratch"

echo
if [ "$fail" -eq 0 ]; then
  echo "SECTION SIGN LINT PASSED"
else
  echo "SECTION SIGN LINT FAILED"
fi
exit "$fail"
