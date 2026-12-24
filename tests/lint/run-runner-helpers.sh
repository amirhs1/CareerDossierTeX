#!/usr/bin/env bash
# run-runner-helpers.sh — controls for tests/lib/runner.sh, fanout.sh, and work.sh
#
# Each control drives one helper over a case its guard exists for, and fails
# when the helper gives the answer it would give with that guard removed.
# `lualatex` and `latexmk` are stubs on PATH that record their arguments and
# exit as told.
#
# Requirements: bash. Run from anywhere. No TeX.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fails=0
scratch="$root/build/runner-helpers-selftest"
rm -rf "$scratch"
mkdir -p "$scratch/bin"

# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
# shellcheck source=tests/lib/work.sh
. "$root/tests/lib/work.sh"

# The stubs. Each call appends its arguments to calls.txt; STUB_FAIL_CALL names
# the call that exits 1, and every other call exits 0.
for tool in lualatex latexmk; do
  cat > "$scratch/bin/$tool" <<'STUB'
#!/usr/bin/env bash
calls="$STUB_DIR/calls.txt"
n=$(( $(wc -l < "$calls" 2>/dev/null || echo 0) + 1 ))
printf '%s\n' "$*" >> "$calls"
echo "stub call $n"
[ -n "${STUB_LOG:-}" ] && printf '%s\n' "$STUB_LOG" > warm.log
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

printf '== runner helpers (tests/lib/runner.sh, fanout.sh, work.sh) ==\n'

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

# Control 6: fanout_warm_fonts refuses a font cache that typesets nullfont. The
# stub exits 0 each time, so only the log can tell the cases apart. A real
# broken cache is out of reach here: this checks how the log is read.
warm() { # <expected> <log text, empty for no log> <what>
  local dir="$scratch/warm-case" got
  rm -rf "$dir"
  stub_reset 0
  STUB_LOG="$2" fanout_warm_fonts "$dir" > /dev/null 2>&1
  got="$?"
  expect "$1" "$got" "fanout_warm_fonts, $3"
}
export STUB_LOG=""
warm 0 'Output written on warm.pdf (1 page).' "clean log"
warm 1 'Missing character: There is no W in font nullfont!' "nullfont in the log"
warm 1 'Font \TU/x not loadable: metric data not found or bad.' "no metric data"
warm 1 '' "no log"
verdict "fanout_warm_fonts refuses a cache that typesets no real font" \
  "Every fixture would compile an empty document and pass (#386)."

# Control 7: fanout_add refuses a name that cannot be part of a file name.
fanout_reset
for name in 'two words' 'a/b' ''; do
  fanout_add "$name" true 2> /dev/null
  expect 1 "$?" "fanout_add, name '$name'"
done
expect 0 "${#fanout_names[@]}" "units added under a refused name"
fanout_add plain true
expect 0 "$?" "fanout_add, name 'plain'"
verdict "fanout_add refuses an empty name, whitespace, and a slash" \
  "Two units could then write one another's result file."

# Control 8: fanout_gather counts a result file it cannot parse as missing.
fanout_reset
mkdir -p "$scratch/gather"
for name in good torn blank; do fanout_add "$name" true; done
printf '0 1\n' > "$scratch/gather/00-good.status"
printf 'x 1\n' > "$scratch/gather/01-torn.status"
: > "$scratch/gather/02-blank.status"
fanout_dispatched=3
fanout_gather "$scratch/gather"
expect "ok NO-RESULT NO-RESULT" "${fanout_states[*]}" "fanout_gather's states"
expect "1 2" "$fanout_completed $fanout_missing" "fanout_gather's completed and missing"
fanout_account > /dev/null
expect 1 "$?" "fanout_account over two unusable results"
verdict "fanout_gather counts an unparsable result as missing" \
  "A torn status file would otherwise pass, or vanish from the count."

# Control 9: work_files reads only the section "The Work", and refuses a
# manifest without a name in it.
manifest="$scratch/manifest.txt"
cat > "$manifest" <<'MANIFEST'
early.sty   named before the section

The Work
--------

manifest.txt     this file
one.sty          a package
two.cls          a class, not three.sty

Distributed with the Work
-------------------------

later.sty        not part of the Work
MANIFEST
found="$(work_files "$manifest")"
expect 0 "$?" "work_files, a manifest with two Work files"
expect "$(printf 'one.sty\ntwo.cls')" "$found" "work_files' list"
grep -v 'one.sty\|two.cls' "$manifest" > "$scratch/no-names.txt"
work_files "$scratch/no-names.txt" > /dev/null
expect 1 "$?" "work_files, no .sty or .cls in the section"
: > "$scratch/empty.txt"
work_files "$scratch/empty.txt" > /dev/null
expect 1 "$?" "work_files, empty manifest"
work_files "$scratch/no-such.txt" > /dev/null
expect 1 "$?" "work_files, missing manifest"
verdict "work_files lists the Work and nothing outside its section" \
  "A lint would check files the license does not cover, or no file at all."

# Control 10: tex_strip counts the backslashes before a percent sign.
strip_line() { printf '%s\n' "$1" | awk "$TEX_STRIP_AWK"'{ print tex_strip($0) }'; }
expect 'a ' "$(strip_line 'a % b')" "tex_strip, a comment"
expect 'a \% b' "$(strip_line 'a \% b')" "tex_strip, a percent sign"
expect 'a \\' "$(strip_line 'a \\% \CDossierHidden')" "tex_strip, a comment after a line break"
expect 'a \% b ' "$(strip_line 'a \% b % c')" "tex_strip, a comment after a percent sign"
expect '' "$(strip_line '% a')" "tex_strip, a whole-line comment"
verdict "tex_strip starts a comment at an unescaped percent sign only" \
  "A name in a comment would count as code, or code after \\% as a comment."

printf '\n'
if [ "$fails" -ne 0 ]; then
  printf 'runner helpers: %d control(s) FAILED.\n' "$fails"
  exit 1
fi
printf 'runner helpers: all controls passed.\n'
exit 0
