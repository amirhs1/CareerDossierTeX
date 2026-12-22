#!/usr/bin/env bash
# run.sh — CareerDossierTeX smoke runner (Phase 1)
#
# Compiles each fixture with LuaLaTeX and checks it against an expected outcome:
#
#   pass  — must compile with exit 0 and a clean log (only allowlisted warnings)
#   fail  — must stop with a nonzero exit, and its log must contain the expected
#           diagnostic substring (proving the *intended* error fired, not an
#           unrelated one)
#   fail-once
#         — as `fail', plus a second substring that must appear exactly once.
#           A rejected class option is owned by one module, so it must be
#           reported by one module (#232). Proving that needs the whole
#           document processed, so these fixtures run without -halt-on-error:
#           under it TeX stops at the first report and a second one further
#           down the preamble would never reach the log.
#
# This is the supported-build and required-failure gate for the resume class.
# It complements the layout runner (page stress) and the extraction runner
# (text layer and reading order).
#
# Requirements: lualatex, xelatex, and pdflatex. Run from anywhere; the
# repository root is put on TEXINPUTS so the root classes and packages resolve.
#
# Usage:
#   ./run.sh                    every fixture — the full suite (CI adds --jobs N)
#   ./run.sh <pattern>          only the fixtures matching <pattern>
#   ./run.sh --list [<pattern>] print the selection and compile nothing
#
# or, through the Makefile:  make smoke FIXTURE=<pattern>
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
# Every output, the PDFs and logs and the .stdout and .diff scratch, goes to
# build/smoke/, never beside the fixtures (#586). The working directory stays
# here, so a fixture's relative \input still resolves against this directory.
out="$root/build/smoke"
cd "$here" || exit 1
export TEXINPUTS="$root:${TEXINPUTS:-}"

# Log guards that answer "could not check" apart from "absent" (#398).
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/log-allow.sh
. "$root/tests/lib/log-allow.sh"

fail=0

# Fixture selection (#359).
#
# With no pattern every fixture runs and nothing about this suite has changed;
# that is the invocation CI makes and the one `make check' makes. A pattern
# selects a subset, so a development loop can re-run the one fixture that failed
# instead of paying for the hundred-odd compiles ahead of it.
#
# The pattern is a shell glob matched anywhere in the basename, so `bad-medium'
# behaves as a substring search while `letter-*' anchors at the start. It is
# left unquoted in the `case' below for exactly that reason.
#
# A pattern that selects nothing exits nonzero rather than reporting a clean
# run. Every assertion here is made per fixture, so a run with no fixtures
# passes all of them, and that is indistinguishable from a suite that checked
# something.
#
# Fixture-level concurrency (#390) is opt-in through `--jobs N`, which
# `make smoke JOBS=N` passes through. With no `--jobs`, or `--jobs 1`, this
# runner takes the serial path below and is the suite it has always been: the
# same fixtures, in the same order, with byte-identical output. That is the
# invocation `make check` makes, and a gate whose result depends on scheduling
# is not a gate. CI's job passes `--jobs "$(nproc)"` instead (#631),
# relying on the accounting assertion below to fail, by name, any fixture that
# left no verdict.
fixture_filter=""
list_only=0
list_units_only=0
jobs=1
while [ "$#" -gt 0 ]; do
  case "$1" in
    --list)   list_only=1; shift ;;
    # The units the drivers would dispatch, which is `--list` plus the checks
    # that are not a fixture compile. tests/lint/run-fixture-filter.sh asserts
    # the two against each other; see "The unit list" below.
    --list-units) list_units_only=1; shift ;;
    --jobs)
      [ "$#" -ge 2 ] || { echo "--jobs needs a value" >&2; exit 2; }
      jobs="$2"; shift 2
      ;;
    --jobs=*) jobs="${1#--jobs=}"; shift ;;
    -*)       echo "unknown option: $1" >&2; exit 2 ;;
    *)        fixture_filter="$1"; shift ;;
  esac
done

case "$jobs" in
  ''|*[!0-9]*) echo "--jobs takes a positive integer, got: $jobs" >&2; exit 2 ;;
esac
[ "$jobs" -ge 1 ] || { echo "--jobs takes a positive integer" >&2; exit 2; }

fixture_matches() {
  [ -z "$fixture_filter" ] && return 0
  case "$1" in
    *$fixture_filter*) return 0 ;;
  esac
  return 1
}

# Fixture expectations, one entry per fixture. The basename ends at the first
# space; the verdict runs from there to the first `|', or to the end of the
# entry when it has none; each later `|' opens a substring:
#
#   "<basename> pass"
#   "<basename> fail|<expected log substring>"
#   "<basename> fail-once|<expected substring>|<substring expected exactly once>"
#
# The verdict is everything between that space and the first `|', so it must be
# exactly `pass', `fail', or `fail-once'. Anything else, such as `Pass' or a
# substring separated by a space (`pass needle'), fails that entry by name
# before anything is compiled (#695); tests/lint/run-smoke-verdicts.sh is the
# control.
#
# Substrings are matched against the log with whitespace flattened, so they may
# span the log's wrapped lines. The `fail-once' pair is split on the last `|',
# so neither substring may contain one.
cases=(
  "resume-valid pass"
  "resume-header-note pass"
  "resume-12pt pass"
  "resume-sans-body pass"
  "resume-sans-body-tagged pass"
  "resume-section-leading pass"
  "resume-section-rule-spacing pass"
  "resume-section-rule-gap pass"
  "resume-section-rule-baseline pass"
  "resume-section-rule-baseline-10pt pass"
  "resume-section-rule-baseline-12pt pass"
  "resume-itemize-alignment pass"
  "resume-itemize-trailing-glue pass"
  "resume-itemize-nested pass"
  "resume-itemize-nested-tagged pass"
  "resume-list-edge-gap pass"
  "resume-list-edge-gap-tagged pass"
  "resume-list-edge-gap-tagged-10pt pass"
  "resume-medium-print pass"
  "resume-medium-screen pass"
  "resume-muted-gray pass"
  "resume-muted-both pass"
  "resume-muted-plain pass"
  "resume-muted-italic pass"
  "resume-entrymeta-inline pass"
  "resume-entrymeta-leader pass"
  "resume-density-option fail|Supported options are 'fontsize', 'margin', 'paper', 'bodyfont', 'medium', 'muted', and 'entrymeta'."
  "resume-missing-name fail|required profile field 'name' is not"
  "resume-bad-fontsize fail-once|Unknown 'fontsize' value '9pt' for careerdossier-resume.|Unknown 'fontsize' value '9pt'"
  "resume-bad-margin fail-once|Unknown 'margin' value 'wide' for careerdossier-resume.|Unknown 'margin' value 'wide'"
  "resume-bad-paper fail|Unknown 'paper' value 'legal' for careerdossier-resume."
  "resume-bad-bodyfont fail|Unknown 'bodyfont' value 'decorative' for careerdossier-resume."
  "resume-bad-medium fail|Unknown 'medium' value 'paper' for careerdossier-resume."
  "resume-bad-muted fail|Unknown 'muted' value 'grey' for careerdossier-resume."
  "resume-bad-entrymeta fail|Unknown 'entrymeta' value 'flush' for careerdossier-resume."
  "resume-bad-section-entrymeta fail|Unknown 'entrymeta' value 'block'."
  "resume-unknown-option fail|Unknown class option 'format'"
  "resume-unknown-entry-key fail|Unknown CDossierEntry key 'employer'"
  "resume-bad-entry-title fail|A CDossierEntry is missing its required 'title'."
  "resume-contact-too-wide fail|is wider than the available contact-line width."
  "resume-shared-profile pass"
  "components-header-stack-doc pass"
  "ats-user-template-doc pass"
  "manual-example-resume pass"
  "manual-example-letter pass"
  "manual-example-cv pass"
  "manual-example-statement-interest pass"
  "manual-example-statement-research pass"
  "manual-example-statement-artist pass"
  "manual-example-statement-purpose pass"
  "cv-valid pass"
  "cv-header-note pass"
  "cv-sans-body pass"
  "cv-shared-profile pass"
  "cv-section-leading pass"
  "cv-section-rule-spacing pass"
  "cv-section-rule-gap pass"
  "cv-section-rule-baseline pass"
  "cv-publication-list-tokens pass"
  "cv-itemize-trailing-glue pass"
  "cv-itemize-nested pass"
  "cv-list-edge-gap pass"
  "cv-list-edge-gap-tagged pass"
  "cv-publication-list-edge-gap pass"
  "cv-publication-list-edge-gap-tagged pass"
  "cv-medium-print pass"
  "cv-medium-screen pass"
  "cv-entrymeta-inline pass"
  "cv-entrymeta-leader pass"
  "cv-density-option fail|Supported options are 'fontsize', 'margin', 'paper', 'bodyfont', 'medium', 'muted', and 'entrymeta'."
  "cv-missing-name fail|required profile field 'name' is not"
  "cv-bad-fontsize fail-once|Unknown 'fontsize' value '9pt' for careerdossier-cv.|Unknown 'fontsize' value '9pt'"
  "cv-bad-margin fail-once|Unknown 'margin' value 'wide' for careerdossier-cv.|Unknown 'margin' value 'wide'"
  "cv-bad-paper fail|Unknown 'paper' value 'legal' for careerdossier-cv."
  "cv-bad-bodyfont fail|Unknown 'bodyfont' value 'decorative' for careerdossier-cv."
  "cv-bad-medium fail|Unknown 'medium' value 'paper' for careerdossier-cv."
  "cv-bad-muted fail|Unknown 'muted' value 'grey' for careerdossier-cv."
  "cv-bad-entrymeta fail|Unknown 'entrymeta' value 'flush' for careerdossier-cv."
  "cv-bad-section-entrymeta fail|Unknown 'entrymeta' value 'block'."
  "cv-unknown-option fail|Unknown class option 'format'"
  "cv-unknown-entry-key fail|Unknown CDossierEntry key 'employer'"
  "cv-bad-entry-title fail|A CDossierEntry is missing its required 'title'."
  "cv-publications-valid pass"
  "cv-publication-missing-authors fail|A manual publication is missing its required 'authors' field."
  "cv-publication-missing-title fail|A manual publication is missing its required 'title' field."
  "cv-publication-outside-list fail|may only be used inside"
  "cv-biblatex-missing-given fail|nonblank 'given' key."
  "cv-biblatex-missing-dependency fail|optional dependency"
  "letter-valid pass"
  "letter-header-note pass"
  "letter-custom-geometry pass"
  "letter-academic-valid pass"
  "letter-industry-10pt pass"
  "letter-industry-11pt pass"
  "letter-industry-12pt pass"
  "letter-academic-10pt pass"
  "letter-academic-11pt pass"
  "letter-academic-12pt pass"
  "letter-sans-body pass"
  "letter-medium-print pass"
  "letter-medium-screen pass"
  "letter-bad-family fail|Unknown 'family' value 'committee' for careerdossier-letter."
  "letter-bad-fontsize fail-once|Unknown 'fontsize' value '13pt' for careerdossier-letter.|Unknown 'fontsize' value '13pt'"
  "letter-bad-margin fail-once|Unknown 'margin' value 'wide' for careerdossier-letter.|Unknown 'margin' value 'wide'"
  "letter-bad-paper fail|Unknown 'paper' value 'legal' for careerdossier-letter."
  "letter-bad-bodyfont fail|Unknown 'bodyfont' value 'decorative' for careerdossier-letter."
  "letter-bad-medium fail|Unknown 'medium' value 'paper' for careerdossier-letter."
  "letter-bad-muted fail|Unknown 'muted' value 'grey' for careerdossier-letter."
  "letter-no-subject pass"
  "letter-no-recipient-subject pass"
  "letter-missing-name fail|required profile field 'name' is not"
  "letter-unknown-option fail|Unknown class option 'format'"
  "letter-unknown-meta-key fail|Unknown \CDossierLetterSetup key"
  "statement-research-valid pass"
  "statement-teaching-valid pass"
  "statement-teaching-philosophy-valid pass"
  "statement-diversity-valid pass"
  "statement-artist-valid pass"
  "statement-purpose-valid pass"
  "statement-default-valid pass"
  "statement-interest-valid pass"
  "statement-section-gap pass"
  "statement-section-style pass"
  "statement-name-10pt pass"
  "statement-name-11pt pass"
  "statement-name-12pt pass"
  "statement-general-interest fail|Unknown statement type 'general-interest'"
  "statement-sans-body pass"
  "statement-medium-print pass"
  "statement-medium-screen pass"
  "statement-muted-gray pass"
  "statement-muted-plain pass"
  "statement-muted-italic pass"
  "statement-bad-medium fail|Unknown 'medium' value 'paper' for careerdossier-statement."
  "statement-bad-muted fail|Unknown 'muted' value 'grey' for careerdossier-statement."
  "statement-empty-type fail|The key 'cdossier/statement/type' requires a value"
  "statement-bad-type fail|Unknown statement type 'grant'"
  "statement-bad-paper fail|Unknown 'paper' value 'legal' for careerdossier-statement."
  "statement-bad-fontsize fail-once|Unknown 'fontsize' value '13pt' for careerdossier-statement.|Unknown 'fontsize' value '13pt'"
  "statement-bad-margin fail-once|Unknown 'margin' value 'wide' for careerdossier-statement.|Unknown 'margin' value 'wide'"
  "statement-bad-bodyfont fail|Unknown 'bodyfont' value 'decorative' for careerdossier-statement."
  "statement-unknown-option fail|Unknown class option 'format'"
  "statement-unknown-meta-key fail|Unknown \CDossierStatementSetup key"
  "statement-bad-section-key fail|Unknown CDossierSection key 'entrymeta'."
  "statement-section-empty-option pass"
  "statement-missing-name fail|required profile field 'name' is not"
  "statement-missing-email fail|required profile field 'email' is not"
  "statement-research-without-affiliation pass"
  "statement-research-blank-affiliation pass"
  "statement-artist-missing-website fail|required profile field 'website'"
)

# The engine contract is a fixture of this suite like any other — it has its own
# engine-contract.tex — but it is not a `cases' entry, because its expectation
# is one per engine rather than a single pass/fail. It joins the universe here
# so a filter can select it and `--list' can name it.
engine_fixture="engine-contract"
engine_needle="Compile with lualatex, not"

selected_cases=()
engine_selected=0
fixture_matches "$engine_fixture" && engine_selected=1
for entry in "${cases[@]}"; do
  fixture_matches "${entry%% *}" && selected_cases+=("$entry")
done
total=$(( ${#cases[@]} + 1 ))
n_selected=$(( ${#selected_cases[@]} + engine_selected ))

if [ "$n_selected" -eq 0 ]; then
  echo "NO FIXTURE MATCHES '$fixture_filter' (of $total in $here)."
  echo "  ./run.sh --list  prints every available fixture name."
  exit 1
fi

if [ "$list_only" -eq 1 ]; then
  [ "$engine_selected" -eq 1 ] && echo "$engine_fixture"
  # Guarded rather than expanded unconditionally: an empty array expansion is an
  # unbound-variable error under `set -u' in bash 3.2, and a filter matching
  # only the engine contract leaves this array empty.
  if [ "${#selected_cases[@]}" -gt 0 ]; then
    for entry in "${selected_cases[@]}"; do echo "${entry%% *}"; done
  fi
  exit 0
fi

# Appended to the closing verdict so a filtered run can never be read as a full
# one. Empty for a full run, which keeps that line byte-identical to before.
scope_note=""
if [ -n "$fixture_filter" ]; then
  scope_note=" (filter '$fixture_filter': $n_selected of $total fixtures — NOT a full run)"
  echo "filter '$fixture_filter': $n_selected of $total fixtures selected"
  echo
fi

# Every block below is a *unit*: a function that prints everything the serial
# runner printed for it, including its trailing blank line, and reports its
# verdict through its return status alone (#390).
#
# That shape is what makes the two paths one path. The serial driver calls these
# in order; the parallel driver dispatches them and replays their captured
# output in the same order. Byte-identical output between the two is therefore
# structural rather than something a test has to keep checking.
#
# The one invasive consequence: a unit may not report by assigning to `fail`,
# because a worker is a subshell and its assignment dies with it — a suite that
# compiled 121 fixtures, lost 120 verdicts, and reported a clean run is exactly
# the failure this repository keeps producing. So every former `fail=1; continue`
# is now `return 1`, and the drivers below own the accumulation.

# Prove the supported-engine contract independently from class behavior. The
# same minimal source must build with LuaLaTeX and fail at the package guard
# (rather than later in fontspec) under both unsupported engines.
smoke_engine_contract() {
  local unit_fail=0 engine job rc engine_log
  echo "== $engine_fixture.tex (engine contract) =="
  smoke_glyph_guard
  if ! runner_lualatex 1 "$out/$engine_fixture-lualatex.stdout" \
      -output-directory="$out" "$engine_fixture.tex"; then
    echo "  LuaLaTeX EXPECTED PASS but compile failed"
    unit_fail=1
  else
    echo "  LuaLaTeX build OK"
  fi
  for engine in xelatex pdflatex; do
    job="$engine_fixture-$engine"
    "$engine" -halt-on-error -interaction=nonstopmode -jobname="$job" \
      -output-directory="$out" "$engine_fixture.tex" > "$out/$job.stdout" 2>&1
    rc=$?
    if [ "$rc" -eq 0 ]; then
      echo "  $engine EXPECTED FAILURE but compile succeeded"
      unit_fail=1
    else
      # Flattened into a variable before it is matched (#398): with the
      # match as the last stage of the pipeline, its early exit under `-q`
      # signals `tr`, and `pipefail` reports "needle absent" for a log that
      # contains it — here, "failed for the wrong reason" about a correct
      # failure.
      if [ -f "$out/$job.log" ]; then
        engine_log="$(tr '\n' ' ' < "$out/$job.log" | tr -s ' ')"
      else
        engine_log="$CDTEXT_UNAVAILABLE"
      fi
      text_contains "$engine_log" "$engine_needle"
      case "$?" in
        0) echo "  $engine failed at the LuaLaTeX guard as intended" ;;
        1)
          echo "  $engine FAILED for the wrong reason: expected '$engine_needle'"
          unit_fail=1
          ;;
        *)
          echo "  $engine LEFT NO READABLE LOG: the reason for its failure was"
          echo "    never checked, so this is not evidence about the guard."
          unit_fail=1
          ;;
      esac
    fi
  done
  echo
  return "$unit_fail"
}

# The header-stack fixture below compiles the worked example
# published in the manual, so it is only worth compiling while the two are the
# same text (#252). Nothing else notices when a documented example is edited and its
# fixture is not -- the fixture keeps building, and the promise it was added to
# keep quietly stops being kept. Compare them before compiling anything.
#
# The documented block is found by its content (the block that declares a
# document *and* opens a header stack), not by the prose around it, so rewording
# the paragraph above the example does not break this.
#
# The source moved from the Markdown API reference to doc/careerdossier.tex when the manual
# became the interface reference (#263), which changed the block delimiters from
# a Markdown fence to the manual's `latexcode' environment and nothing else.
# Retargeting a control is how one silently stops covering (#399), so the
# no-block case below is a failure rather than a skip: a manual this cannot find
# an example in is indistinguishable from a manual that no longer publishes one.
#
# It is gated on its own fixture being selected (#359): the claim it makes
# is about that fixture, and a run that does not compile it has no business
# reporting on it.
smoke_doc_drift() {
  local unit_fail=0 doc_source doc_fixture
  doc_source="$root/doc/careerdossier.tex"
  doc_fixture="$here/components-header-stack-doc.tex"
  echo "== manual worked example == components-header-stack-doc.tex =="
  awk '
    /^\\begin[{]latexcode[}]$/ { inblock = 1; buf = ""; next }
    inblock && /^\\end[{]latexcode[}]$/ {
                            inblock = 0
                            if (buf ~ /CDossierHeaderBegin/ && buf ~ /documentclass/)
                              { found++; out = buf }
                            next
                          }
    inblock               { buf = buf $0 "\n" }
    END                   { if (found != 1) exit 1; printf "%s", out }
  ' "$doc_source" > "$out/doc-example.stdout"
  if [ $? -ne 0 ]; then
    echo "  FAILED to locate exactly one worked example in doc/careerdossier.tex"
    unit_fail=1
  else
    awk '/^\\documentclass/ { p = 1 } p' "$doc_fixture" > "$out/doc-fixture.stdout"
    runner_compare "$out/doc-example.stdout" "$out/doc-fixture.stdout" "$out/doc-example.diff"
    case "$?" in
      0) echo "  documented example and fixture are identical" ;;
      1)
        echo "  DRIFTED — the fixture no longer compiles what the manual publishes:"
        sed 's/^/    /' "$out/doc-example.diff"
        unit_fail=1
        ;;
      *)
        echo "  EMPTY EXAMPLE: the worked example extracted from doc/careerdossier.tex is empty"
        unit_fail=1
        ;;
    esac
  fi
  echo
  return "$unit_fail"
}

# One case, by its index into `selected_cases`.
#
# The index rather than the entry text is what a worker is handed, and that is
# deliberate: several entries carry single quotes (`Unknown 'fontsize' value
# '9pt'`), so passing the text through the dispatcher's `eval` would need
# quoting that is easy to get subtly wrong and whose failure mode is a fixture
# silently checking the wrong needle. A subshell inherits the array, so an index
# needs no quoting at all.
smoke_case() {
  local entry base rest expect needle once tex rc passes unexpected flat count needle_state
  entry="${selected_cases[$1]}"
  base="${entry%% *}"; rest="${entry#* }"
  expect="${rest%%|*}"; needle=""; once=""
  [ "$rest" != "$expect" ] && needle="${rest#*|}"
  if [ "$expect" = "fail-once" ]; then once="${needle##*|}"; needle="${needle%|*}"; fi
  tex="$base.tex"
  echo "== $tex ($expect) =="
  # Before the compile and the fixture check: the `case' below has a branch for
  # each verdict and none for anything else, so an unread verdict would pass
  # (#695).
  case "$expect" in
    pass|fail|fail-once) ;;
    *)
      echo "  UNKNOWN VERDICT '$expect' in the entry \"$entry\""
      echo "    expected pass, fail, or fail-once; see \"Fixture expectations\"."
      return 1
      ;;
  esac
  if { [ "$expect" != pass ] && [ -z "$needle" ]; } \
     || { [ "$expect" = fail-once ] && [ -z "$once" ]; }; then
    echo "  EMPTY NEEDLE in the entry \"$entry\""
    echo "    a $expect entry names the log text that proves the intended error."
    return 1
  fi
  if [ ! -f "$tex" ]; then echo "  MISSING fixture $tex"; return 1; fi
  smoke_glyph_guard

  # `fail-once' counts reports across the whole preamble, so it must not stop
  # at the first one, and is the one compile here that does not go through
  # runner_lualatex. Every other expectation keeps -halt-on-error.
  #
  # The `medium=print' folio prints the total page count, which the first pass
  # writes to the .aux file, so these fixtures take a second pass;
  # runner_lualatex returns 2 when that rerun is the pass that failed.
  passes=1
  if [ "$expect" = pass ] && [[ "$base" = *-medium-print ]]; then
    passes=2
  fi
  if [ "$expect" = "fail-once" ]; then
    lualatex -interaction=nonstopmode -output-directory="$out" "$tex" > "$out/$base.stdout" 2>&1
  else
    runner_lualatex "$passes" "$out/$base.stdout" -output-directory="$out" "$tex"
  fi
  rc=$?

  case "$expect" in
    pass)
      if [ "$rc" -eq 1 ]; then
        echo "  EXPECTED PASS but compile failed (see $out/$base.log)"; return 1
      elif [ "$rc" -ne 0 ]; then
        echo "  EXPECTED PASS but footer rerun failed (see $out/$base.log)"; return 1
      fi
      unexpected="$(runner_log_scan "$out/$base.log" "$LOG_ALLOW")"
      case "$?" in
        1) ;;
        0)
          echo "  UNEXPECTED LOG LINES:"; printf '%s\n' "$unexpected" | sed 's/^/    /'
          return 1
          ;;
        *) echo "  UNREADABLE LOG: $out/$base.log was not scanned"; return 1 ;;
      esac
      echo "  build OK, log clean"
      ;;
    fail|fail-once)
      if [ "$rc" -eq 0 ]; then
        echo "  EXPECTED FAILURE but compile succeeded"; return 1
      fi
      # A message longer than the terminal width is wrapped, and TeX prefixes
      # every continuation line with the reporting module in parentheses. That
      # marker lands mid-sentence and would break any needle spanning the wrap,
      # so it is removed before matching. Dropping it costs nothing: the module
      # is still named in the "! Package <module> Error:" opening.
      flat="$CDTEXT_UNAVAILABLE"
      if [ -s "$out/$base.log" ]; then
        flat="$(tr '\n' ' ' < "$out/$base.log" | tr -s ' ' \
          | sed 's/(careerdossier-[a-z]*)[[:space:]]*/ /g' | tr -s ' ')"
      fi
      text_contains "$flat" "$needle"; needle_state=$?
      if [ "$needle_state" -eq 1 ]; then
        echo "  FAILED for the wrong reason: expected '$needle' in the log"; return 1
      elif [ "$needle_state" -ne 0 ]; then
        echo "  LOG NOT READABLE: '$needle' was never looked for, so this"
        echo "    failure has not been shown to be the expected one."
        return 1
      elif [ -n "$once" ]; then
        # -o prints one line per match, so this counts occurrences rather than
        # matching lines; the log has already been flattened to a single line.
        count="$(printf '%s' "$flat" | grep -oF "$once" | wc -l | tr -d ' ')"
        if [ "$count" != "1" ]; then
          echo "  REPORTED $count TIMES, expected exactly 1: '$once'"; return 1
        fi
        echo "  failed as intended, reported once ($needle)"
      else
        echo "  failed as intended ($needle)"
      fi
      ;;
  esac
  return 0
}

# --------------------------------------------------------------------------
# The unit list.
#
# Built once and used by both drivers, so the serial and parallel paths cannot
# select different work: there is one list, and `--list-units` prints it for
# tests/lint/run-fixture-filter.sh to hold to account against `--list`. A
# runner whose parallel path quietly dispatched a subset would otherwise report
# a clean run of something other than the suite.
unit_names=()
unit_cmds=()

[ "$engine_selected" -eq 1 ] \
  && { unit_names+=("$engine_fixture"); unit_cmds+=("smoke_engine_contract"); }

# #252's drift check is its own unit rather than part of the fixture's
# own: it printed before every compile when this ran serially, and keeping that
# position is what makes the two paths' output identical.
if fixture_matches components-header-stack-doc; then
  unit_names+=("components-header-stack-doc-drift")
  unit_cmds+=("smoke_doc_drift")
fi

# #450's drift check, gated the same way and for the same reason (#359).

# #458's manual-example-*.tex fixtures deliberately register no drift unit here.
# Their published-text comparison is a source-level invariant over a whole
# chapter, owned by no single fixture, and it needs no compile to make -- so it
# lives in tests/lint/run-manual-examples.sh, which runs first in `make check'
# and on the TeX-free CI lint runner. The two units above stay here because each
# is a claim about one fixture, which is what a unit named for a fixture can
# carry.

for (( i = 0; i < ${#selected_cases[@]}; i++ )); do
  unit_names+=("${selected_cases[$i]%% *}")
  unit_cmds+=("smoke_case $i")
done

if [ "$list_units_only" -eq 1 ]; then
  printf '%s\n' ${unit_names[@]+"${unit_names[@]}"}
  exit 0
fi

# Emptied here, after both listings have exited, so a listing deletes
# nothing and no verdict is read from an earlier run's log.
rm -rf "$out"
mkdir -p "$out" || exit 1

# --------------------------------------------------------------------------
# The two drivers. Same units, same order; the only difference is how many are
# in flight, and — for the parallel one — the accounting assertion that a unit
# which left no verdict is a failure rather than a smaller denominator.

# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
scratch="$root/build/fanout/smoke"
rm -rf "$scratch"
mkdir -p "$scratch" || { echo "cannot create $scratch" >&2; exit 2; }

# The glyph guard (#693), required on both paths before the first compile. A
# nullfont run compiles every expected-pass fixture empty, and a fixture that
# must fail can still fail as intended without a font; only this build says
# which run it was. Under fan-out it matters twice over: several LuaLaTeX
# processes racing to build a cold luaotfload cache is precisely when it goes
# wrong, so it runs once before dispatch. Serially it runs at the first unit
# that compiles, so an entry that fails by name before any compile (an unknown
# verdict, #695) still needs no TeX; tests/lint/run-smoke-verdicts.sh runs on
# the TeX-free lint runner for that reason. `exit`, not `return`: a run with no
# real font must stop, not count one failed fixture and go on.
glyph_guard_done=0
smoke_glyph_guard() {
  [ "$glyph_guard_done" -eq 1 ] && return 0
  fanout_warm_fonts "$scratch" || exit 1
  glyph_guard_done=1
}

if [ "$jobs" -eq 1 ]; then
  for (( i = 0; i < ${#unit_names[@]}; i++ )); do
    eval "${unit_cmds[$i]}" || fail=1
  done
else
  fanout_reset
  for (( i = 0; i < ${#unit_names[@]}; i++ )); do
    fanout_add "${unit_names[$i]}" "${unit_cmds[$i]}" || exit 2
  done

  echo "fixture concurrency: $jobs at a time (serial in \`make check\`)"
  smoke_glyph_guard
  echo
  fanout_run "$jobs" "$scratch"
  fanout_gather "$scratch"
  fanout_replay "$scratch"
  fanout_account fixtures || fail=1
  for (( i = 0; i < ${#unit_names[@]}; i++ )); do
    case "${fanout_states[$i]}" in
      FAILED*) fail=1 ;;
    esac
  done
fi

echo
[ "$fail" -eq 0 ] && echo "ALL SMOKE FIXTURES PASSED$scope_note" \
                  || echo "SMOKE FIXTURES FAILED$scope_note"
exit "$fail"
