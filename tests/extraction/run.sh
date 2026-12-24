#!/usr/bin/env bash
# run.sh — CareerDossierTeX extraction fixture runner
#
# Compiles each *.tex fixture in this directory with LuaLaTeX and gates it on:
#
#   1. Poppler (pdftotext) extraction vs. the committed *.expected.txt baseline.
#   2. No /ActualText in the PDF (#72). PDFKit-class consumers concatenate
#      per-word /ActualText spans and merge words; Poppler recovers the spaces
#      from glyph geometry, so check 1 cannot see it.
#   3. Apple PDFKit extraction vs. the committed *.pdfkit.txt baseline: the path
#      behind Preview, Quick Look, Spotlight, Safari, and macOS copy/paste.
#      macOS only; elsewhere the baseline must still exist and pass check 4.
#   4. No U+FFFD or Private Use Area code point in the extracted text or in a
#      committed baseline.
#   5. No log warning outside tests/lib/log-allow.sh.
#   6. The assertions assertions.txt names for the fixture.
#
# and, after the fixtures, on
#
#   7. The print and screen halves of the link-decoration pair extracting alike.
#
# PDFKit and Poppler impose different line structure on multi-column layout, so
# each keeps its own baseline.
#
# Requirements: lualatex, pdftotext (poppler). PDFKit check additionally needs
# macOS + osascript. Run from anywhere.
# Regenerate baselines intentionally with:  ./run.sh --update
# On Linux, --update refreshes only the Poppler baselines; regenerate the PDFKit
# ones on macOS.
#
# Usage:
#   ./run.sh                    every fixture — the full suite, and what CI runs
#   ./run.sh <pattern>          only the fixtures matching <pattern>
#   ./run.sh --list [<pattern>] print the selection and compile nothing
#   ./run.sh --update [<pat>]   regenerate the selected baselines
#
# or, through the Makefile:  make extract-test FIXTURE=<pattern>
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
cd "$here" || exit 1
# Put the repository root on TEXINPUTS so fixtures that load the CareerDossierTeX
# classes and packages resolve them; standalone fixtures are unaffected.
root="$(cd "$here/../.." && pwd)"
export TEXINPUTS="$root:${TEXINPUTS:-}"

# Every output, the PDFs and logs and the .stdout, .got, and .diff scratch, goes
# to build/extraction/, never beside the fixtures (#586). The committed
# baselines (*.expected.txt, *.pdfkit.txt) stay here, and --update writes them
# here; so does the working directory, so \input{$tex} still resolves.
out="$root/build/extraction"
mkdir -p "$out" || exit 1

# Extracted-text guards that answer "could not check" apart from "absent"
# (#398).
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/log-allow.sh
. "$root/tests/lib/log-allow.sh"

# Which fixture gets which assertion beyond its baselines: assertions.txt,
# read once here (#781). A table that names a fixture no longer on disk stops
# the run before any build, so a renamed fixture cannot quietly lose them.
# shellcheck source=tests/lib/assertions.sh
. "$root/tests/lib/assertions.sh"
assertions_load "$here/assertions.txt" "$here" contact-wrap contact-item \
  pdf-title pdf-title-note pdf-author || exit 2

# Fixture selection (#359). The pattern is a shell glob matched anywhere
# in the basename, so `resume` behaves as a substring search and `statement-*`
# anchors at the start; it is left unquoted in the `case` below for that reason.
# With no pattern every fixture runs, which is what CI and `make check` invoke.
#
# A pattern selecting nothing exits nonzero rather than reporting a clean run:
# every assertion here is made per fixture, so a run with no fixtures passes all
# of them and looks exactly like a suite that checked something.
#
# `--update` composes with a pattern, which is the safer default for a baseline
# regeneration — it rewrites only the baselines the change was meant to move.
fixture_filter=""
list_only=0
update=0
for arg in "$@"; do
  case "$arg" in
    --update) update=1 ;;
    --list)   list_only=1 ;;
    -*)       echo "unknown option: $arg" >&2; exit 2 ;;
    *)        fixture_filter="$arg" ;;
  esac
done

fixtures=()
total=0
for tex in *.tex; do
  total=$(( total + 1 ))
  if [ -z "$fixture_filter" ]; then
    fixtures+=("$tex")
  else
    case "${tex%.tex}" in
      *$fixture_filter*) fixtures+=("$tex") ;;
    esac
  fi
done

if [ "${#fixtures[@]}" -eq 0 ]; then
  echo "NO FIXTURE MATCHES '$fixture_filter' (of $total in $here)."
  echo "  ./run.sh --list  prints every available fixture name."
  exit 1
fi

if [ "$list_only" -eq 1 ]; then
  for tex in "${fixtures[@]}"; do echo "${tex%.tex}"; done
  exit 0
fi

# Appended to the closing verdict so a filtered run can never be read as a full
# one. Empty for a full run, which keeps that line byte-identical to before.
scope_note=""
if [ -n "$fixture_filter" ]; then
  scope_note=" (filter '$fixture_filter': ${#fixtures[@]} of $total fixtures — NOT a full run)"
  echo "filter '$fixture_filter': ${#fixtures[@]} of $total fixtures selected"
  echo
fi

fail=0

# Checked before the first compile, as tests/links/run.sh does (#695). Without
# Poppler the extraction below captured nothing, and `--update` then wrote that
# empty text over every selected *.expected.txt and reported a clean run.
if ! command -v pdftotext > /dev/null 2>&1; then
  echo "pdftotext (Poppler) is required: this suite compares extracted text"
  echo "against its baselines and has nothing to compare, or to write, without it."
  exit 1
fi

# The glyph guard (#693): one small build, after `--list` and before any
# fixture compiles, that must prove it typeset real glyphs. A nullfont build
# extracts empty text, and `--update` must never write a baseline from it.
# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
fanout_warm_fonts "$root/build/glyph-guard/extraction" || exit 1

# PDFKit is macOS-only. Probe once rather than per fixture.
pdfkit=0
if [ "$(uname -s)" = "Darwin" ] && command -v osascript > /dev/null 2>&1; then
  pdfkit=1
else
  echo "note: not macOS (or osascript missing) — skipping the PDFKit checks."
  echo "      The /ActualText guard still covers issue #72 on this platform."
  echo
fi

# Compare captured text against a committed baseline, writing the observed text
# to <slot>.got and the difference to <slot>.diff. Returns runner_compare's
# three states: 0 same, 1 differs, 2 could not compare.
compare_to_baseline() { # <baseline> <observed text> <slot>
  printf '%s\n' "$2" > "$3.got"
  runner_compare "$1" "$3.got" "$3.diff"
}

# Well-formedness of the extracted text. ARCHITECTURE.md, "What "ATS-friendly"
# means, and the layout rules that follow", forbids the replacement character and
# Private Use Area code points.
#
# A baseline comparison cannot make this claim: regenerate the file over a
# defect and every later run goes green on it. So the committed baselines are
# scanned too. Nor does the log scan cover it: a font that has the glyph but a
# wrong or absent ToUnicode entry for it warns about nothing.
#
# Returns 0 clean, 1 not clean — the caller's polarity, not the predicate's.
# Scans are counted, because a scan that never ran looks like one that passed.
wf_scans=0
wf_bad=0
check_wellformed() { # <what> <text>
  local report
  report="$(text_bad_codepoints "$2")"
  case "$?" in
    1) wf_scans=$(( wf_scans + 1 )); return 0 ;;
    0)
      wf_scans=$(( wf_scans + 1 )); wf_bad=$(( wf_bad + 1 ))
      echo "  MALFORMED EXTRACTED TEXT ($1):"
      printf '%s\n' "$report" | sed 's/^/    /'
      echo "    Extracted text must carry the intended Unicode characters, not"
      echo "    replacement (U+FFFD) or Private Use Area (U+E000-U+F8FF) code"
      echo "    points. A page that renders correctly can still extract this"
      echo "    way through a wrong or absent ToUnicode entry, which is why no"
      echo "    log warning accompanies it. See ARCHITECTURE.md, \"What"
      echo "    \"ATS-friendly\" means, and the layout rules that follow\"."
      return 1
      ;;
    *)
      echo "  UNCHECKABLE EXTRACTED TEXT ($1): the code-point scan could not run."
      echo "    This is not a clean result — nothing was established about the"
      echo "    text. See tests/lib/text.sh and issue #398."
      return 1
      ;;
  esac
}

for tex in "${fixtures[@]}"; do
  base="${tex%.tex}"; exp="$base.expected.txt"; kexp="$base.pdfkit.txt"
  echo "== $tex =="
  wf_scans=0; wf_bad=0
  if [ ! -f "$exp" ] && [ "$update" -eq 0 ]; then
    echo "  MISSING baseline $exp (run with --update to create)"; fail=1; continue
  fi

  # Uncompressed, so /ActualText is greppable without qpdf or mutool.
  lua_input="\\pdfvariable compresslevel=0 \\pdfvariable objcompresslevel=0 \\input{$tex}"
  # The second pass resolves end-of-document labels such as the
  # academic-letter total-page footer.
  runner_lualatex 2 "$out/$base.stdout" -jobname="$base" \
    -output-directory="$out" "$lua_input"
  case "$?" in
    0) ;;
    1) echo "  COMPILE FAILED (see $out/$base.log)"; fail=1; continue ;;
    *) echo "  RERUN FAILED (see $out/$base.log)"; fail=1; continue ;;
  esac

  # A failed extraction stops this fixture before `--update` can write its
  # output as a baseline (#695); under `pipefail` the status is pdftotext's.
  if ! got="$(pdftotext -enc UTF-8 "$out/$base.pdf" - | runner_normalize)"; then
    echo "  PDFTOTEXT FAILED on $out/$base.pdf: nothing was compared or written"
    fail=1; continue
  fi

  # Before any baseline is consulted, and before `--update` can write one.
  # A regeneration that would bless malformed text says so on the run that
  # performs it, rather than on some later run against the blessed file.
  check_wellformed "poppler, this run" "$got" || fail=1
  if [ "$pdfkit" -eq 1 ]; then
    if ! kgot="$(osascript -l JavaScript "$here/pdfkit-extract.js" "$out/$base.pdf" \
                 | runner_normalize)"; then
      echo "  PDFKIT FAILED on $out/$base.pdf: nothing was compared or written"
      fail=1; continue
    fi
    check_wellformed "pdfkit, this run" "$kgot" || fail=1
  fi

  if assertions_has "$base" contact-wrap; then
    contact_text="$(text_extract "$out/$base.pdf" -layout | runner_normalize)"
    text_matches "$contact_text" '^[[:space:]]*\||\|[[:space:]]*$'; state=$?
    if [ "$state" -eq 0 ]; then
      echo "  ORPHAN CONTACT SEPARATOR in extracted visual line"; fail=1
    elif [ "$state" -ne 1 ]; then
      echo "  UNCHECKABLE CONTACT SEPARATORS: no -layout text for $base"; fail=1
    else
      echo "  wrapped contact lines have no orphan separators"
    fi
    contact_item_fail=0
    contact_items="$(assertions_get "$base" contact-item)" || {
      echo "  NO contact-item ENTRY for $base in assertions.txt"
      fail=1; contact_item_fail=1
    }
    while IFS= read -r item; do
      text_contains "$contact_text" "$item"; state=$?
      if [ "$state" -eq 1 ]; then
        echo "  SPLIT CONTACT ITEM: $item"; fail=1; contact_item_fail=1
      elif [ "$state" -ne 0 ]; then
        echo "  UNCHECKABLE CONTACT ITEM: $item"; fail=1; contact_item_fail=1
      fi
    done <<EOF
$contact_items
EOF
    if [ "$contact_item_fail" -eq 0 ]; then
      echo "  every contact item remains on one visual line"
    fi
  fi

  # The statement class derives PDF identity from the full page-one title, not
  # the abbreviated running title. Pin both fields on the statement fixtures
  # the table names; pdfinfo ships with the same Poppler dependency as
  # pdftotext.
  if expected_pdf_title="$(assertions_get "$base" pdf-title)"; then
    pdf_title="$(pdfinfo "$out/$base.pdf" | sed -n 's/^Title:[[:space:]]*//p')"
    pdf_author="$(pdfinfo "$out/$base.pdf" | sed -n 's/^Author:[[:space:]]*//p')"
    if [ "$pdf_title" != "$expected_pdf_title" ]; then
      echo "  WRONG PDF TITLE: $pdf_title"; fail=1
    else
      echo "  PDF title uses $(assertions_get "$base" pdf-title-note)"
    fi
    if [ "$pdf_author" != "$(assertions_get "$base" pdf-author)" ]; then
      echo "  WRONG PDF AUTHOR: $pdf_author"; fail=1
    else
      echo "  PDF author uses the profile name"
    fi
  fi

  if [ "$update" -eq 1 ]; then
    printf '%s\n' "$got" > "$exp"; echo "  baseline updated: $exp"
    if [ "$pdfkit" -eq 1 ]; then
      printf '%s\n' "$kgot" > "$kexp"
      echo "  baseline updated: $kexp"
    fi
    continue
  fi

  # Both committed baselines, on every platform. Reading a file needs no
  # macOS, so the PDFKit baseline is scanned on Linux CI too — it is committed
  # there and can be regenerated over a defect there just the same. Only the
  # *capture* above is platform-gated.
  check_wellformed "baseline $exp" "$(cat "$exp")" || fail=1
  if [ -f "$kexp" ]; then
    check_wellformed "baseline $kexp" "$(cat "$kexp")" || fail=1
  else
    echo "  MISSING baseline $kexp (run with --update on macOS to create)"; fail=1
  fi

  compare_to_baseline "$exp" "$got" "$out/$base"
  case "$?" in
    0) echo "  extraction OK (poppler)" ;;
    1) echo "  EXTRACTION MISMATCH:"; sed 's/^/    /' "$out/$base.diff"; fail=1 ;;
    *) echo "  UNCOMPARABLE: $exp is empty, so nothing was compared"; fail=1 ;;
  esac

  # Per-word /ActualText spans carry no interword space, so any
  # consumer that trusts them over glyph geometry merges adjacent words (#72). The
  # package must not emit them at all.
  # -a: the PDF is uncompressed but still binary-ish, and grep without it
  # collapses every hit into a single "Binary file matches" line.
  if grep -qa '/ActualText' "$out/$base.pdf"; then
    n="$(grep -oa '/ActualText' "$out/$base.pdf" | wc -l | tr -d ' ')"
    echo "  /ActualText PRESENT ($n spans) — see issue #72."
    echo "    PDFKit-class consumers (Preview, Spotlight, Safari, copy/paste)"
    echo "    will merge adjacent words. Do not re-enable"
    echo "    engine-specific ActualText generation in careerdossier-typography.sty."
    fail=1
  else
    echo "  no /ActualText spans"
  fi

  if [ "$pdfkit" -eq 1 ] && [ -f "$kexp" ]; then
    compare_to_baseline "$kexp" "$kgot" "$out/$base.pdfkit"
    case "$?" in
      0) echo "  extraction OK (pdfkit)" ;;
      1)
        echo "  PDFKIT EXTRACTION MISMATCH:"; sed 's/^/    /' "$out/$base.pdfkit.diff"
        fail=1
        ;;
      *) echo "  UNCOMPARABLE: $kexp is empty, so nothing was compared"; fail=1 ;;
    esac
  fi

  # Warning triage: any Warning, Missing character, substitution, or Overfull
  # box not on the allowlist fails, as in tests/smoke/run.sh and
  # tests/bibliography/run.sh.
  unexpected="$(runner_log_scan "$out/$base.log" "$LOG_ALLOW")"
  case "$?" in
    1) echo "  log clean (allowlisted warnings only)" ;;
    0)
      echo "  UNEXPECTED LOG LINES:"; printf '%s\n' "$unexpected" | sed 's/^/    /'
      fail=1
      ;;
    *) echo "  UNREADABLE LOG: $out/$base.log was not scanned"; fail=1 ;;
  esac

  # Named as a count so a fixture that scanned nothing is legible as such.
  # Expect 3 off macOS (poppler capture, both baselines) and 4 on it. The clean
  # wording is claimed only when nothing was found: a summary asserting "no
  # U+FFFD" directly beneath a MALFORMED report is the kind of contradictory
  # green line this suite exists to avoid.
  if [ "$wf_scans" -eq 0 ]; then
    echo "  NO CODE-POINT SCAN RAN for $base — the guard covered nothing."; fail=1
  elif [ "$wf_bad" -ne 0 ]; then
    echo "  code-point scan: $wf_bad of $wf_scans scans found forbidden characters"
  else
    echo "  text well-formed: $wf_scans scans, no U+FFFD, no U+E000-U+F8FF"
  fi
done

# Cross-medium identity (#278).
#
# The two fixtures below share one body include and differ in one class option,
# `medium'. Under `screen' a rule is drawn beneath author-written \href anchor
# text; under `print' nothing is. The rule is ink, and ink is all it may be — an
# ATS, a recruiter's copy-paste, and a screen reader must read the identical
# document either way.
#
# Each fixture is already gated against its own baseline above. This compares
# the two baselines to each other, so the property survives the one thing a
# per-fixture check cannot catch: an intended-looking change regenerated into
# both files at once. The names are listed rather than derived, because the
# claim is about this specific pair.
#
# Under a fixture filter (#359) it runs whenever *either* member is
# selected, not only when both are. It compares committed baselines rather than
# fresh output, so one member is enough to make the comparison meaningful — and
# selecting exactly one is the case that most needs it: `--update` on a single
# member rewrites that baseline and leaves its sibling's alone, which is
# precisely how the pair would drift apart.
medium_pair_selected=0
for member in resume-link-decoration-print resume-link-decoration-screen; do
  case " ${fixtures[*]} " in
    *" $member.tex "*) medium_pair_selected=1 ;;
  esac
done

echo
echo "== cross-medium identity =="
if [ "$medium_pair_selected" -eq 0 ]; then
  echo "  skipped: filter '$fixture_filter' selected neither"
  echo "    resume-link-decoration-print nor resume-link-decoration-screen"
fi
for extractor in expected pdfkit; do
  [ "$medium_pair_selected" -eq 1 ] || continue
  a="$here/resume-link-decoration-print.$extractor.txt"
  b="$here/resume-link-decoration-screen.$extractor.txt"
  if [ ! -f "$a" ] || [ ! -f "$b" ]; then
    echo "  MISSING one of the $extractor baselines for the medium pair"; fail=1
    continue
  fi
  runner_compare "$a" "$b" "$out/medium-pair.$extractor.diff"
  case "$?" in
    0)
      echo "  print and screen extract identically ($extractor)"
      rm -f "$out/medium-pair.$extractor.diff"
      ;;
    1)
      echo "  MEDIUM PAIR MISMATCH ($extractor): the screen decoration reached the text layer"
      sed 's/^/    /' "$out/medium-pair.$extractor.diff"
      fail=1
      ;;
    *) echo "  UNCOMPARABLE MEDIUM PAIR ($extractor): a baseline is empty"; fail=1 ;;
  esac
done

echo
[ "$fail" -eq 0 ] && echo "ALL EXTRACTION FIXTURES PASSED$scope_note" \
                  || echo "EXTRACTION FIXTURES FAILED$scope_note"
exit "$fail"
