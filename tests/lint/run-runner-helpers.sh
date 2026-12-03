#!/usr/bin/env bash
# run-runner-helpers.sh — the committed negative controls for
# tests/lib/runner.sh.
#
# Each control drives one helper over a case its guard exists for, and fails
# when the helper gives the answer it would give with that guard removed. No
# TeX runs: `lualatex` and `latexmk` are stubs on PATH that record their
# arguments and exit as told. So this runs in the sub-second `lint` slot and on
# the TeX-free CI lint runner, next to tests/lint/run-text-guards.sh.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fails=0
scratch="$root/build/runner-helpers-selftest"
rm -rf "$scratch"
mkdir -p "$scratch/bin"

# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"

# The stubs. Each call appends its arguments to calls.txt; STUB_FAIL_CALL names
# the call that exits 1, and every other call exits 0.
for tool in lualatex latexmk; do
  cat > "$scratch/bin/$tool" <<'STUB'
#!/usr/bin/env bash
calls="$STUB_DIR/calls.txt"
n=$(( $(wc -l < "$calls" 2>/dev/null || echo 0) + 1 ))
printf '%s\n' "$*" >> "$calls"
echo "stub call $n"
[ "$n" -eq "${STUB_FAIL_CALL:-0}" ] && exit 1
exit 0
STUB
  chmod +x "$scratch/bin/$tool"
done
PATH="$scratch/bin:$PATH"
export STUB_DIR="$scratch"

stub_reset() { # <call that fails, 0 for none>
  rm -f "$scratch/calls.txt"
  export STUB_FAIL_CALL="$1"
}

# <expected> <got> <what>. A disagreement is named, never only counted.
misses=0
expect() {
  [ "$1" = "$2" ] && return 0
  printf '  FAIL: %s answered %s, expected %s\n' "$3" "$2" "$1"
  misses=$((misses + 1))
}

verdict() { # <control name> <what the guard is for>
  if [ "$misses" -eq 0 ]; then
    printf '  ok: %s\n' "$1"
  else
    printf '  FAIL: %s\n        %s\n' "$1" "$2"
    fails=$((fails + 1))
  fi
  misses=0
}

printf '== runner helpers (tests/lib/runner.sh) ==\n'

# Control 1: runner_lualatex reads every pass's status. A first pass that fails
# followed by a second that succeeds must report pass 1, not success.
t="$scratch/compile.stdout"
stub_reset 1; runner_lualatex 2 "$t" fixture.tex
expect 1 "$?" "runner_lualatex, first of two passes failing"
stub_reset 2; runner_lualatex 2 "$t" fixture.tex
expect 2 "$?" "runner_lualatex, second of two passes failing"
stub_reset 0; runner_lualatex 2 "$t" fixture.tex
expect 0 "$?" "runner_lualatex, both passes succeeding"
expect 2 "$(grep -c '^stub call' "$t")" "lines of the two-pass transcript"
expect "-halt-on-error -interaction=nonstopmode fixture.tex" \
  "$(head -1 "$scratch/calls.txt")" "runner_lualatex's arguments"
verdict "runner_lualatex reports the pass that failed, and keeps every pass's transcript" \
  "A compile that ignored a failed pass would test what a failed build left behind."

# Control 2: runner_latexmk always forces the rebuild with -g, and returns
# latexmk's status.
stub_reset 0; runner_latexmk "$scratch/latexmk.stdout" -outdir=out fixture.tex
expect 0 "$?" "runner_latexmk, succeeding"
expect "-g -lualatex -interaction=nonstopmode -halt-on-error -outdir=out fixture.tex" \
  "$(cat "$scratch/calls.txt")" "runner_latexmk's arguments"
stub_reset 1; runner_latexmk "$scratch/latexmk.stdout" fixture.tex
expect 1 "$?" "runner_latexmk, failing"
verdict "runner_latexmk passes -g and returns latexmk's status" \
  "Without -g latexmk judges an earlier build in the same directory (#312)."

# Control 3: the log scans answer "could not check" for a missing or empty log,
# and otherwise report the lines they were not allowed to ignore.
log="$scratch/fixture.log"
runner_log_scan "$scratch/no-such.log" '' > /dev/null
expect 2 "$?" "runner_log_scan, missing log"
: > "$log"
runner_log_scan "$log" '' > /dev/null
expect 2 "$?" "runner_log_scan, empty log"
runner_log_overfull "$scratch/no-such.log" > /dev/null
expect 2 "$?" "runner_log_overfull, missing log"
printf 'This is LuaHBTeX\nPackage hyperref Warning: Rerun to get it right\n' > "$log"
runner_log_scan "$log" 'rerun' > /dev/null
expect 1 "$?" "runner_log_scan, only an allowed warning"
runner_log_scan "$log" '' > /dev/null
expect 0 "$?" "runner_log_scan, the same warning with nothing allowed"
printf 'Overfull \\hbox (1.5pt too wide) in paragraph\n' >> "$log"
found="$(runner_log_scan "$log" 'rerun')"
expect 0 "$?" "runner_log_scan, an overfull box"
expect 'Overfull \hbox (1.5pt too wide) in paragraph' "$found" "runner_log_scan's report"
found="$(runner_log_overfull "$log")"
expect 0 "$?" "runner_log_overfull, an overfull box"
expect 'Overfull \hbox (1.5pt too wide) in paragraph' "$found" "runner_log_overfull's report"
printf 'This is LuaHBTeX\n! Undefined control sequence.\n' > "$log"
runner_log_scan "$log" '' > /dev/null
expect 1 "$?" "runner_log_scan, a pattern only the extra ERE names"
runner_log_scan "$log" '' 'Undefined control sequence' > /dev/null
expect 0 "$?" "runner_log_scan, the same line with the extra ERE"
runner_log_overfull "$log" > /dev/null
expect 1 "$?" "runner_log_overfull, a log with no overfull box"
verdict "the log scans tell a missing log from a clean one" \
  "A scan that read a missing log as clean passed every build that wrote none."

# Control 4: runner_normalize removes the form-feed byte and keeps its line,
# and trims the trailing blank lines. `foo` is the line BSD sed's `/^\f/d`
# deletes; `page two` is the one GNU sed's does.
got="$(printf 'alpha\nfoo\n\fpage two\n\n \n\f' | runner_normalize | od -An -c | tr -s ' ')"
want="$(printf 'alpha\nfoo\npage two\n' | od -An -c | tr -s ' ')"
expect "$want" "$got" "runner_normalize"
verdict "runner_normalize keeps the text on a form feed's line and trims the end" \
  "A normalization that dropped a page's first line would bless a baseline without it."

# Control 5: runner_compare refuses to compare against a missing or empty
# baseline, because diff calls two empty files the same.
: > "$scratch/empty.txt"
: > "$scratch/observed.txt"
runner_compare "$scratch/empty.txt" "$scratch/observed.txt" "$scratch/c.diff"
expect 2 "$?" "runner_compare, empty baseline and empty observation"
runner_compare "$scratch/no-such.txt" "$scratch/observed.txt" "$scratch/c.diff"
expect 2 "$?" "runner_compare, missing baseline"
printf 'Ada Lovelace\n' > "$scratch/baseline.txt"
runner_compare "$scratch/baseline.txt" "$scratch/no-such.txt" "$scratch/c.diff"
expect 2 "$?" "runner_compare, missing observation"
printf 'Ada Lovelace\n' > "$scratch/observed.txt"
runner_compare "$scratch/baseline.txt" "$scratch/observed.txt" "$scratch/c.diff"
expect 0 "$?" "runner_compare, equal texts"
printf 'Ada Byron\n' > "$scratch/observed.txt"
runner_compare "$scratch/baseline.txt" "$scratch/observed.txt" "$scratch/c.diff"
expect 1 "$?" "runner_compare, different texts"
expect 1 "$(grep -c '^+Ada Byron$' "$scratch/c.diff")" "runner_compare's diff file"
verdict "runner_compare answers \"could not compare\" without a baseline" \
  "Two empty files compare equal, so an empty extraction passed an empty baseline."

printf '\n'
if [ "$fails" -ne 0 ]; then
  printf 'runner helpers: %d control(s) FAILED.\n' "$fails"
  exit 1
fi
printf 'runner helpers: all controls passed.\n'
exit 0
