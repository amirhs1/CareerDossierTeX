#!/usr/bin/env bash
# render-common.sh — the build and log-scan steps the render-*.sh scripts share.
#
# A library, sourced rather than executed. The caller sets `root', `work' (its
# scratch folder), and `output' (its folder under build/).

# shellcheck source=tests/lib/runner.sh
. "${root:?}/tests/lib/runner.sh"

# Every job whose log held a diagnostic, for the caller's review record.
diagnostic_jobs=()

# render_compile <job> <source>
#
# Two passes from the repository root, the PDF and log in $work. Ends the run
# when a pass fails.
render_compile() {
  local job="$1" source="$2" pass=0
  (cd "$root" && runner_lualatex 2 "${work:?}/$job.stdout" \
    -output-directory="$work" -jobname="$job" "$source") || pass=$?
  if [ "$pass" -ne 0 ]; then
    echo "FAILED: $job did not compile on pass $pass; its transcript ends:"
    tail -20 "$work/$job.stdout" | sed 's/^/  /'
    exit 1
  fi
}

# render_diagnostics <job>
#
# Prints the log lines a reviewer has to see, or nothing. Returns 2 when
# there was no log to read.
render_diagnostics() {
  local state=0
  runner_log_scan "$work/$1.log" 'Neither unicode-math nor lua-unicode-math' \
    'Undefined control sequence' || state=$?
  [ "$state" -le 1 ] || return 2
  return 0
}

# compile_and_check <job> <source>
#
# Builds one PDF into $output with its log, and reports a diagnostic as a
# warning, so one bad combination does not stop the others.
compile_and_check() {
  local job="$1" source="$2" unexpected pages
  render_compile "$job" "$source"
  if ! unexpected="$(render_diagnostics "$job")"; then
    echo "FAILED: $job left no log to scan"
    exit 1
  fi
  pages="$(grep -oE 'Output written on .*\(([0-9]+) page' "$work/$job.log" \
           | grep -oE '\(([0-9]+) page' | grep -oE '[0-9]+' | tail -1)"
  cp "$work/$job.pdf" "${output:?}/$job.pdf"
  cp "$work/$job.log" "$output/$job.log"

  if [ -n "$unexpected" ]; then
    diagnostic_jobs+=("$job")
    echo "  built: $job.pdf (${pages:-?} pages) — WARNING: see $job.log"
    printf '%s\n' "$unexpected" | sed 's/^/    /'
  else
    echo "  built: $job.pdf (${pages:-?} pages)"
  fi
}
