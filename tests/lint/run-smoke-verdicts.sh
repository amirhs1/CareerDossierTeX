#!/usr/bin/env bash
# run-smoke-verdicts.sh — the smoke runner refuses an unreadable entry (#695)
#
# `smoke_case` in tests/smoke/run.sh has a branch for each verdict, `pass`,
# `fail`, and `fail-once`. An entry it cannot read, such as `foo Pass` or a
# `fail` with no needle, must fail the suite, not match nothing and pass.
#
# This plants such entries in a scratch copy of the runner and runs each one
# alone. Each must make the runner exit nonzero, print the finding, UNKNOWN
# VERDICT or EMPTY NEEDLE, and quote the planted entry. The runner checks the
# entry before it looks for the fixture, so no fixture is needed.
#
# Requirements: bash and awk. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
runner="$root/tests/smoke/run.sh"

scratch="$root/build/lint/smoke-verdicts"
rm -rf "$scratch"
mkdir -p "$scratch/tests/smoke" "$scratch/tests/lib" || exit 2
cp "$root"/tests/lib/*.sh "$scratch/tests/lib/" || exit 2

fail=0
arms=0

# One planted entry per arm. Each basename is selected alone by its own filter,
# so the runner's verdict line is about that entry and nothing else.
while IFS='	' read -r want planted; do
  [ -n "$planted" ] || continue
  arms=$(( arms + 1 ))
  base="${planted%% *}"
  # Insert the entry as the first element of `cases`; refuse a runner that has
  # no such array.
  if ! awk -v entry="$planted" '
         { print }
         /^cases=[(]$/ && !done { printf "  \"%s\"\n", entry; done = 1 }
         END { if (!done) exit 1 }
       ' "$runner" > "$scratch/tests/smoke/run.sh"; then
    echo "  CANNOT PLANT: no 'cases=(' line in $runner"
    fail=1
    continue
  fi
  chmod +x "$scratch/tests/smoke/run.sh"
  output="$("$scratch/tests/smoke/run.sh" "$base" 2>&1)"
  rc=$?
  problems=""
  [ "$rc" -ne 0 ] || problems="$problems exit-0"
  case "$output" in *"$want"*) ;; *) problems="$problems no-${want// /-}" ;; esac
  case "$output" in *"\"$planted\""*) ;; *) problems="$problems entry-not-named" ;; esac
  if [ -z "$problems" ]; then
    echo "  rejected by name (exit $rc, $want): \"$planted\""
  else
    echo "  NOT REJECTED: \"$planted\" (exit $rc;$problems)"
    printf '%s\n' "$output" | sed 's/^/    | /'
    fail=1
  fi
done <<'EOF'
UNKNOWN VERDICT	verdictcontrol-capital Pass
UNKNOWN VERDICT	verdictcontrol-spaced pass needle
UNKNOWN VERDICT	verdictcontrol-unknown fail-twice|needle
UNKNOWN VERDICT	verdictcontrol-bare
EMPTY NEEDLE	verdictcontrol-noneedle fail
EMPTY NEEDLE	verdictcontrol-emptyneedle fail|
EOF

if [ "$arms" -eq 0 ]; then
  echo "NO ARM RAN: the control checked nothing."
  fail=1
fi

echo
[ "$fail" -eq 0 ] && echo "SMOKE VERDICT CONTROL PASSED ($arms entries rejected)" \
                  || echo "SMOKE VERDICT CONTROL FAILED"
exit "$fail"
