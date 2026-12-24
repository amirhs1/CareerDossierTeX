#!/usr/bin/env bash
# control.sh — runs one of a suite's own checks over an input built to break it.
#
# A library, sourced rather than executed. The caller sources tests/lib/text.sh
# first.
#
# control <label> <expected text, or OK> <check> <argument>...
#
# The check is a function that prints what it found and returns 0 only for a
# clean input. With an expected text, the check must fail and print that text;
# with OK, it must pass. A control that does not go as expected prints what the
# check answered and sets controls_failed to 1, which the caller must read.
#
# Give every check an OK control as well: a check that rejects everything would
# satisfy the others.

controls_failed=0

control() {
  local label="$1" want="$2" got rc
  shift 2
  got="$("$@")"
  rc="$?"
  if [ "$want" = OK ]; then
    [ "$rc" -eq 0 ] && { echo "  $label: passes, as it must"; return 0; }
  elif [ "$rc" -ne 0 ] && text_contains "$got" "$want"; then
    echo "  $label: reported, as it must be"
    return 0
  fi
  echo "  CONTROL FAILED: $label"
  echo "    expected '$want', but the check returned $rc and printed:"
  printf '%s\n' "${got:-(nothing)}" | sed 's/^/      /'
  # shellcheck disable=SC2034  # the caller reads it
  controls_failed=1
  return 1
}

# control_word <x> <y> <text>: one word box as `pdftotext -bbox' prints it, 40bp
# wide and 12bp tall.
control_word() {
  printf '<word xMin="%s" yMin="%s" xMax="%s" yMax="%s">%s</word>\n' \
    "$1" "$2" "$(($1 + 40))" "$(($2 + 12))" "$3"
}
