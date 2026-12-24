#!/usr/bin/env bash
# fixture.sh — the failure report and the single-pass compile that the metadata
# and annotations runners share. Sourced, never executed.
#
# The caller sources tests/lib/runner.sh first, and sets:
#   here   the directory that holds its fixtures
#   work   the output directory, which exists
#   fail   0; record_failure sets it to 1

# record_failure <message>
# shellcheck disable=SC2034  # the caller reads fail
record_failure() {
  echo "  FAIL: $1"
  fail=1
}

# compile_fixture <fixture file name> <job name>
#
# Returns 1, with the failure recorded and the end of the transcript printed,
# when the fixture does not compile.
# shellcheck disable=SC2154  # the caller sets work and here
compile_fixture() {
  local source="$1" job="$2"
  if ! runner_lualatex 1 "$work/$job.stdout" -output-directory="$work" \
      -jobname="$job" "$here/$source"; then
    record_failure "$source did not compile"
    tail -20 "$work/$job.stdout" | sed 's/^/    /'
    return 1
  fi
}
