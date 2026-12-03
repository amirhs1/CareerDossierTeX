#!/usr/bin/env bash
# runner.sh — the compile, log-scan, normalize, and compare steps the suites'
# runners share.
#
# WHAT THIS IS
#
# A library, sourced rather than executed. Until #781 each tests/*/run.sh
# wrote these four steps out by hand, and the copies drifted: one scan treated
# a missing log as a clean one, one normalization deleted the line after a form
# feed instead of the form feed, and the latexmk calls disagreed about `-g`.
# Each helper here owns one step and one guard, and
# tests/lint/run-runner-helpers.sh holds a negative control for each guard.
#
# THE CONTRACT
#
# The helpers that answer a question answer it in three states, as
# tests/lib/text.sh does, because "could not be checked" is not a verdict:
#
#   runner_log_scan, runner_log_overfull
#     0  found     the log holds lines the caller did not allow; they are printed
#     1  clean     it holds none
#     2  unknown   there was no log to read, or grep could not read it
#   runner_compare
#     0  same      the observed text equals the baseline
#     1  differs   it does not; the difference is in the diff file
#     2  unknown   there was no baseline, or nothing observed, to compare
#
# A caller MUST treat 2 as a failure of its own. What a runner then does with
# a failure (print and set a flag, `return 1`, or `exit 1`) stays in the runner.
#
# WHAT STAYS IN THE RUNNERS
#
# A compile whose flags differ on purpose: smoke's `fail-once` fixtures, which
# drop -halt-on-error to count every report; the unsupported engines of
# smoke's engine contract; and the two builds that must not halt, the
# bibliography's missing-database control and tagging's non-blocking BibLaTeX
# feasibility build. Each says why where it runs.
#
# WHERE IT RUNS
#
# macOS /bin/bash 3.2 as well as modern bash: no namerefs, no process
# substitution, no `wait -n`.

# The diagnostics every full log scan reports unless the caller allows them.
RUNNER_LOG_DIAGNOSTICS='Warning:|Missing character|Font shape.*undefined|substituting|Overfull'

# runner_lualatex <passes> <transcript> <lualatex argument>...
#
# Runs `lualatex -halt-on-error -interaction=nonstopmode <argument>...` the
# given number of times. The first pass writes the transcript and each later
# pass appends to it. Returns 0 when every pass succeeded, and otherwise the
# number of the pass that failed, so a caller can tell a failed compile (1)
# from a failed rerun (2 and later).
#
# The guard is that every pass's status is read. A loop that read only the
# last one would pass a fixture whose first pass failed and whose second
# compiled what the first left behind.
runner_lualatex() {
  local passes="$1" transcript="$2" pass=1
  shift 2
  while [ "$pass" -le "$passes" ]; do
    if [ "$pass" -eq 1 ]; then
      lualatex -halt-on-error -interaction=nonstopmode "$@" > "$transcript" 2>&1 \
        || return "$pass"
    else
      lualatex -halt-on-error -interaction=nonstopmode "$@" >> "$transcript" 2>&1 \
        || return "$pass"
    fi
    pass=$((pass + 1))
  done
  return 0
}

# runner_latexmk <transcript> <latexmk argument>...
#
# Runs `latexmk -g -lualatex -interaction=nonstopmode -halt-on-error
# <argument>...` with its output in the transcript, and returns latexmk's
# status.
#
# The guard is `-g`. Without it latexmk treats an up-to-date PDF as done, so a
# run in a directory that holds an earlier build judges that build and reports
# on the previous state of the package, Biber warnings included (#312).
runner_latexmk() {
  local transcript="$1"
  shift
  latexmk -g -lualatex -interaction=nonstopmode -halt-on-error "$@" \
    > "$transcript" 2>&1
}

# runner_log_grep_ <log> <grep option> <ERE> <allow ERE, or empty>
#
# The shared half of the two scans below. The guard is the first line: a log
# that is missing or empty answers 2. Before #781 the scans read
# `grep ... "$log" || true`, and a missing log gave the same empty output as a
# clean one, so a build that wrote no log passed its scan.
runner_log_grep_() {
  local log="$1" opt="$2" ere="$3" allow="$4" hits rc
  [ -s "$log" ] || return 2
  hits="$(grep "$opt" -- "$ere" "$log")"
  rc="$?"
  [ "$rc" -eq 1 ] && return 1
  [ "$rc" -eq 0 ] || return 2
  if [ -n "$allow" ]; then
    hits="$(grep -viE -- "$allow" <<< "$hits")"
    rc="$?"
    [ "$rc" -eq 1 ] && return 1
    [ "$rc" -eq 0 ] || return 2
  fi
  printf '%s\n' "$hits"
  return 0
}

# runner_log_scan <log> <allow ERE, or empty> [extra ERE]
#
# Prints every line of the log that matches RUNNER_LOG_DIAGNOSTICS, or the
# extra ERE, case-insensitively, and does not match the allow ERE. An empty
# allow ERE allows nothing.
runner_log_scan() {
  local ere="$RUNNER_LOG_DIAGNOSTICS"
  [ -n "${3:-}" ] && ere="$ere|$3"
  runner_log_grep_ "$1" -iE "$ere" "$2"
}

# runner_log_overfull <log>
#
# Prints every `Overfull \hbox` line of the log: the narrower scan of the
# suites that assert line setting rather than a clean log.
runner_log_overfull() {
  runner_log_grep_ "$1" -E 'Overfull \\hbox' ''
}

# runner_normalize
#
# A filter: removes every form-feed byte and the blank lines at the end of the
# text, so the text of a page break compares the same on every platform.
#
# The guard is that the byte goes and the line stays. pdftotext starts each
# page after the first with a form feed on the line of that page's first text,
# so `sed '/^\f/d'` deletes that line on GNU sed. BSD sed reads `\f` as a
# plain `f`, so there it deletes every line that starts with one. `tr` treats
# the byte the same on both. The trim uses awk, not a sed loop, because BSD
# and GNU sed parse `{$d;N;ba}` differently.
runner_normalize() {
  tr -d '\014' | awk '{ line[NR] = $0 }
                      END { last = NR
                            while (last > 0 && line[last] ~ /^[[:space:]]*$/) last--
                            for (i = 1; i <= last; i++) print line[i] }'
}

# runner_compare <baseline> <observed file> <diff file>
#
# Writes `diff -u <baseline> <observed file>` to the diff file. Compares two
# ordinary files, never a /dev/fd path: a restricted sandbox denies re-opening
# a pipe, and diff then fails having compared nothing (#392).
#
# The guard is the first line: a baseline that is missing or empty answers 2.
# Diff calls two empty files the same, so an extraction that produced nothing,
# compared with a baseline that holds nothing, would pass.
runner_compare() {
  local rc
  [ -s "$1" ] || return 2
  [ -f "$2" ] || return 2
  diff -u "$1" "$2" > "$3"
  rc="$?"
  [ "$rc" -le 1 ] && return "$rc"
  return 2
}
