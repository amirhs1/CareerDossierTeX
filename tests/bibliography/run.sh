#!/usr/bin/env bash
# run.sh — the bibliography suite: what Biber and careerdossier-biblatex put on
# the page. Its sections, in order:
#
#   * cv-bibliography.tex builds without a Biber or LaTeX warning, and its
#     extracted text matches the baseline: ydnt order, and the DOI, e-print,
#     URL precedence;
#   * each entry number shares its entry's baseline;
#   * \bibitemsep and \biblabelsep follow the CV's list tokens, at
#     \begin{document} and when the bibliography prints;
#   * a multi-word author name is bolded, and a declaration that matches no
#     name is reported;
#   * a DOI that wraps at its own hyphen extracts intact;
#   * the shipped example renders as many entries as its database declares;
#   * a negative control: that check rejects a document whose database is
#     missing.
#
# The baseline comes from a fixture this suite owns, never from the shipped
# example, so an edit to the example cannot turn it red. For the same reason
# the example's check counts entries and pins no content.
#
# The example must be built here because it writes a root-relative database
# path. When that path does not resolve, latexmk exits 0 and a PDF ships
# without its entries.
#
# Requirements: lualatex, latexmk, Biber, and pdftotext. mutool is optional;
# without it the bold-run check is skipped with a notice.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
# Every output of the fixture builds goes to build/bibliography/, never beside
# the fixtures (#586). The committed baselines (*.expected.txt) and the
# databases stay here, and so does the working directory, so a fixture's
# directory-local \addbibresource still resolves against it.
out="$root/build/bibliography"
mkdir -p "$out" || exit 1
cd "$here" || exit 1
export TEXINPUTS="$root:${TEXINPUTS:-}"

# The glyph guard (#693): one small build, before any fixture compiles, that
# must prove it typeset real glyphs. A nullfont build gives the comparisons
# below empty text to read, and `--update` must never write a baseline from it.
# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/control.sh
. "$root/tests/lib/control.sh"

# A missing tool fails the suite and never skips it: every assertion below
# reads what Biber wrote, so a run without Biber has checked nothing.
missing_tool=0
for tool in biber latexmk pdftotext; do
  if ! command -v "$tool" > /dev/null 2>&1; then
    echo "MISSING REQUIRED TOOL: $tool. This suite cannot run without it."
    missing_tool=1
  fi
done
[ "$missing_tool" -eq 0 ] || exit 1

fanout_warm_fonts "$root/build/glyph-guard/bibliography" || exit 1

# biber_log_scan <blg>
#
# Prints Biber's warnings and errors. 0 found, 1 clean, 2 could not be read,
# as in tests/lib/runner.sh; a missing log answers 2, never 1.
biber_log_scan() {
  [ -s "$1" ] || return 2
  grep -Ei '(^| - )(WARN|ERROR) -' "$1"
}

# entry_pairing <word boxes>
#
# Prints each entry number with the first word on its baseline. Returns 1 when
# a number has none, or when there is no number at all.
entry_pairing() {
  local pairing
  pairing="$(awk -F'"' '
        BEGIN { tol = 2 }
        # <word xMin=".." yMin=".." xMax=".." yMax="..">text</word>
        /<word /{
          text = $0; sub(/^[^>]*>/, "", text); sub(/<\/word>.*$/, "", text)
          xmin = $2 + 0; ymin = $4 + 0; xmax = $6 + 0
          if (text ~ /^[0-9]+\)$/ && labelymin[text] == "") {
            labelymin[text] = ymin; labelxmax[text] = xmax
            order[++n] = text
            next
          }
          # Leftmost word to the right of a label, on that label|s baseline. The
          # tolerance is deliberate: a bibliography line mixes roman, bold, and
          # small text, whose reported yMin differs by a fraction of a point on
          # one and the same typeset baseline. Requiring exact equality would
          # match a later word on the line instead of the entry|s first word.
          for (l in labelymin)
            if (labelymin[l] - ymin < tol && ymin - labelymin[l] < tol \
                && xmin > labelxmax[l] \
                && (entry[l] == "" || xmin < entryxmin[l])) {
              entry[l] = text; entryxmin[l] = xmin; gap[l] = xmin - labelxmax[l]
            }
        }
        END {
          for (i = 1; i <= n; i++) {
            l = order[i]
            if (entry[l] == "")
              printf "UNPAIRED %s (no word shares its baseline)\n", l
            else
              printf "ok %s -> %s (gap %.3fpt)\n", l, entry[l], gap[l]
          }
          if (n == 0) print "NO LABELS FOUND"
        }' <<< "$1")"
  printf '%s\n' "$pairing" | sed 's/^/    /'
  # Here-string, not `printf | grep -q'. Under `pipefail' grep exits on its first
  # match and the producer can die of SIGPIPE, so the pipeline reports failure
  # precisely when the pattern *did* match — an inverted gate. tests/links/run.sh
  # documents the same trap.
  if grep -qE '^(UNPAIRED|NO LABELS FOUND)' <<< "$pairing"; then
    echo "  ENTRY NUMBER NOT PAIRED WITH ITS ENTRY"
    return 1
  fi
}

# biber_log_answer <blg>: biber_log_scan's status as text, and 0 only for a
# clean log.
biber_log_answer() {
  local rc
  biber_log_scan "$1"
  rc="$?"
  echo "status $rc"
  [ "$rc" -eq 1 ]
}

# The controls: each hands one check above an input that breaks one property.
bibliography_controls() {
  local dir="$out/controls" page='<page width="612" height="792">
'
  mkdir -p "$dir" || { controls_failed=1; return; }
  echo "== controls =="
  # These lines have the form Biber prints on its console, which is the one the
  # scan matches. A .blg line opens with `[9] Utils.pm:410> WARN -', which it
  # does not match.
  printf 'INFO - This is Biber\n' > "$dir/clean.blg"
  control "a clean Biber log" OK biber_log_answer "$dir/clean.blg"
  printf 'WARN - Entry x is odd\n' > "$dir/warn.blg"
  control "a Biber log with a warning" "status 0" biber_log_answer "$dir/warn.blg"
  printf 'ERROR - Cannot find x.bib\n' > "$dir/error.blg"
  control "a Biber log with an error" "status 0" biber_log_answer "$dir/error.blg"
  control "a missing Biber log" "status 2" biber_log_answer "$dir/no-such.blg"

  control "an entry number on its entry's baseline" OK \
    entry_pairing "$page$(control_word 72 100 '1)'; control_word 120 101 Lovelace)"
  control "an entry number off its entry's baseline" "UNPAIRED 1)" \
    entry_pairing "$page$(control_word 72 100 '1)'; control_word 120 103 Lovelace)"
  control "a bibliography without entry numbers" "NO LABELS FOUND" \
    entry_pairing "$page$(control_word 120 100 Lovelace)"
}
bibliography_controls
[ "$controls_failed" -eq 0 ] || exit 1

base="cv-bibliography"
expected="$base.expected.txt"
update=0
[ "${1:-}" = "--update" ] && update=1

# Every latexmk build here goes through runner_latexmk, which passes -g:
# without it a stale build survived a package change during #312. The one
# exception is the negative control at the end, which must not halt.
echo "== $base.tex (latexmk + Biber) =="
if ! runner_latexmk "$out/$base.stdout" -outdir="$out" "$base.tex"; then
  echo "  BUILD FAILED (see $out/$base.log and $out/$base.blg)"
  exit 1
fi

biber_lines="$(biber_log_scan "$out/$base.blg")"
biber_rc="$?"
if [ "$biber_rc" -gt 1 ]; then
  echo "  UNREADABLE BIBER LOG: $out/$base.blg was not scanned"
  exit 1
fi
if [ "$biber_rc" -eq 0 ]; then
  echo "  BIBER WARNINGS/ERRORS:"
  printf '%s\n' "$biber_lines" | sed 's/^/    /'
  # If Biber rejected the `date` of every entry that has one, the fault is its
  # date parser, not this fixture's data: the years vanish and the ydnt sort
  # order silently comes out wrong. Counting `date` fields rather
  # than entries keeps this correct if a `year`-only entry is added later. Biber
  # is a PAR-packed binary that unpacks its Perl runtime -- including the
  # DateTime modules only the `date` path uses -- into a per-user cache under
  # TMPDIR, which macOS purges periodically. An incomplete cache breaks `date`
  # while the legacy `year` field, which needs no DateTime, keeps working. Name
  # that here so the next reader does not re-derive it; the gate still fails.
  dated="$(grep -Ec '^[[:space:]]*date[[:space:]]*=' publications.bib || true)"
  rejected="$(grep -Eic "Invalid format .* of date field" "$out/$base.blg" || true)"
  if [ "$rejected" -gt 0 ] && [ "$rejected" -eq "$dated" ]; then
    echo
    echo "  DIAGNOSIS: Biber rejected the 'date' field of all $dated entries."
    echo "  This is a local Biber install fault, not a fixture-data problem."
    echo "  The same fixture passes in CI on the pinned TeX Live container, so"
    echo "  it is this install rather than Biber in general. To repair it:"
    echo
    echo "    rm -rf \"\${TMPDIR:-/tmp}\"/par-*   # drop Biber's unpacked cache"
    echo "    biber --version                   # re-unpack, then re-run"
    echo
    echo "  If that does not help, see tests/README.md (\"BibLaTeX/Biber"
    echo "  fixture\"). Do not switch the fixture to 'year=' and do not relax"
    echo "  this gate: either would hide a genuinely wrong bibliography."
  fi
  exit 1
fi
unexpected="$(runner_log_scan "$out/$base.log" '')"
case "$?" in
  1) ;;
  0)
    echo "  UNEXPECTED LATEX LOG LINES:"
    printf '%s\n' "$unexpected" | sed 's/^/    /'
    exit 1
    ;;
  *) echo "  UNREADABLE LOG: $out/$base.log was not scanned"; exit 1 ;;
esac

raw="$(text_extract "$out/$base.pdf")"
if text_is_unavailable "$raw"; then
  echo "  UNREADABLE PDF: pdftotext could not read $out/$base.pdf"
  exit 1
fi
got="$(printf '%s\n' "$raw" | runner_normalize)"

# The observed text goes to a scratch file so `diff` reads two ordinary paths.
# This was `diff -u "$expected" <(printf '%s\n' "$got")` until #392, which
# fails under a restricted sandbox with `diff: /dev/fd/63: Operation not
# permitted` — a denial on diff's own input, which this runner then reported as
# BIBLIOGRAPHY EXTRACTION MISMATCH above an empty diff. That reads as a fixture
# or sorting defect, which is the most expensive way to be told the sandbox
# denied a pipe. tests/check-parallel.sh avoids process substitution for the
# same reason and is the in-repo precedent.
printf '%s\n' "$got" > "$out/$base.got"

if [ "$update" -eq 1 ]; then
  printf '%s\n' "$got" > "$expected"
  echo "  baseline updated: $expected"
elif [ ! -f "$expected" ]; then
  echo "  MISSING baseline $expected (run with --update to create)"
  exit 1
else
  runner_compare "$expected" "$out/$base.got" "$out/$base.diff"
  case "$?" in
    0) echo "  ordering and identifier precedence OK" ;;
    1)
      echo "  BIBLIOGRAPHY EXTRACTION MISMATCH:"
      sed 's/^/    /' "$out/$base.diff"
      exit 1
      ;;
    *) echo "  UNCOMPARABLE: $expected is empty, so nothing was compared"; exit 1 ;;
  esac
fi

echo "  Biber completed without warnings/errors"

# Assert label/entry association from the geometry rather than from pdftotext's
# line grouping (#199). The baseline above pins the default extractor's
# *output*, which is what a naive consumer sees, but that output depends on
# Poppler's column heuristic and so can shift with the extractor version. Each
# entry number shares a baseline with the first word of its entry in the page
# content, and that is a property of the PDF itself: check it directly, so a
# future Poppler change is distinguishable from a real regression here.
echo "== $base.pdf (each entry number shares its entry's baseline) =="
entry_pairing "$(pdftotext -bbox "$out/$base.pdf" -)" || exit 1

# The bibliography's inter-entry gap must stay tied to the CV's calibrated list
# token instead of drifting back to a fixed length. The fixture raises its own
# package error on a mismatch, so a clean build is the assertion.
echo "== bibitemsep-token.tex (bibitemsep tracks CDossierRecordItemSepSkip) =="
if ! runner_latexmk "$out/bibitemsep-token.stdout" -outdir="$out" "bibitemsep-token.tex"; then
  echo "  \\bibitemsep does not track \\CDossierRecordItemSepSkip"
  echo "  (see $out/bibitemsep-token.log)"
  exit 1
fi
echo "  bibitemsep tracks CDossierRecordItemSepSkip"

# The label/entry gap must stay tied to the shared list label token rather than
# drifting back to BibLaTeX's 2\labelsep, which lands it on the threshold where
# pdftotext's default mode splits the numbers into their own column (#199).
echo "== biblabelsep-token.tex (biblabelsep tracks CDossierListLabelSep) =="
if ! runner_latexmk "$out/biblabelsep-token.stdout" -outdir="$out" "biblabelsep-token.tex"; then
  echo "  \\biblabelsep does not track \\CDossierListLabelSep"
  echo "  (see $out/biblabelsep-token.log)"
  exit 1
fi
echo "  biblabelsep tracks CDossierListLabelSep"

# The two fixtures above compare at \begin{document}. This one overrides both
# tokens after the package has loaded and compares inside the printed
# bibliography, where CDossierItemize reads them too (#243). It runs Biber, and
# fails its own build if the bibliography never printed.
echo "== list-tokens-late-override.tex (bibliography reads the list tokens when printed) =="
if ! runner_latexmk "$out/list-tokens-late-override.stdout" -outdir="$out" "list-tokens-late-override.tex"; then
  echo "  the bibliography did not follow a late list-token override"
  echo "  (see $out/list-tokens-late-override.log)"
  exit 1
fi
echo "  the bibliography reads CDossierListLabelSep and CDossierRecordItemSepSkip when printed"

# LaTeX wraps a package warning over several lines and prefixes every
# continuation with the package name, so no multi-word phrase in a message
# survives a grep for it. Undo the wrapping before matching on the text; the
# blank line after the last continuation ends the block.
biblatex_warning_text() { # <log-file>
  sed -n '/careerdossier-biblatex Warning/,/^$/p' "$1" \
    | sed 's/^(careerdossier-biblatex)[[:space:]]*//' \
    | tr '\n' ' '
}

# --------------------------------------------------------------------------
# Multi-word name parts in \CDossierHighlightAuthor (#541).
#
# Biber does not separate the words of a multi-word name part with a space: it
# writes a delimiter macro, so `given = {Maria Elena}' reaches the comparison as
# `Maria\bibnamedelima Elena'. A declaration written the way the name reads
# therefore matched nothing and reported nothing -- the document compiled, the
# entry rendered, and the name was left in the regular weight.
#
# Only the weight distinguishes the two outcomes, so this asserts the bold run
# and not the extracted text, which is character-for-character identical either
# way. tests/regression/biblatex-profile.lvt covers the matcher itself and needs
# no toolchain at all; this is the end-to-end statement, over a real database, a
# real Biber run, and the weight actually in the PDF.
echo "== highlight-multiword.tex (a multi-word name part is bolded) =="
if ! runner_latexmk "$out/highlight-multiword.stdout" -outdir="$out" "highlight-multiword.tex"; then
  echo "  BUILD FAILED (see $out/highlight-multiword.log)"
  exit 1
fi
# A declaration that matched is silent, and one that matched nothing warns. This
# fixture declares a name the database contains, so a warning here is the
# matcher regressing rather than the fixture being wrong.
if grep -q 'careerdossier-biblatex Warning' "$out/highlight-multiword.log"; then
  echo "  THE DECLARATION MATCHED NOTHING:"
  echo "    $(biblatex_warning_text "$out/highlight-multiword.log")"
  exit 1
fi
# The weight is only readable from the content stream's font switches, which
# needs MuPDF; poppler reports no font alongside extracted text.
# tests/tagging/run.sh skips its MuPDF gates the same way rather than failing a
# run without it, and the workflow installs mupdf-tools in this job so CI always
# performs it.
if command -v mutool >/dev/null 2>&1; then
  bold="$(mutool draw -F stext -o - "$out/highlight-multiword.pdf" 2>/dev/null | awk '
    /<font /{ f = $0; sub(/.*name="/, "", f); sub(/".*/, "", f) }
    /<char /{ if (f ~ /Bold/) { c = $0; sub(/.*c="/, "", c); sub(/".*/, "", c)
                               printf "%s", c } }
    END { print "" }')"
  echo "    bold run: [$bold]"
  bold_ok=1
  # The declared author, both parts. The given name is the one the delimiter
  # broke, and the family name is what a reader sees, so assert both.
  case "$bold" in *"Van den Berg"*) ;; *) bold_ok=0 ;; esac
  case "$bold" in *"M. E."*)        ;; *) bold_ok=0 ;; esac
  if [ "$bold_ok" -ne 1 ]; then
    echo "  THE MULTI-WORD NAME IS NOT BOLD."
    echo "  This is issue #541 and it is silent by construction: the build"
    echo "  exits 0, the entry renders, and only the weight is wrong."
    exit 1
  fi
  # Negative control. The second author is shaped exactly like the first and is
  # not declared; if it is bold too, the matcher is matching everything and the
  # assertion above proves nothing.
  case "$bold" in
    *Cruz*|*"A. S."*)
      echo "  NEGATIVE CONTROL FIRED: the undeclared author is bold as well,"
      echo "    so the assertion above cannot see a matcher that bolds every"
      echo "    name. Do not relax it."
      exit 1
      ;;
  esac
  echo "  the declared multi-word name is bold and the undeclared one is not"
else
  echo "  SKIPPED bold-run assertion (mutool not installed)"
fi

# --------------------------------------------------------------------------
# An unmatched declaration is diagnosable (#541).
#
# The silence was half the defect: with no warning, the only way to discover
# that a declaration had not taken effect was to read the .bbl by hand. This
# fixture declares a family name spelled with the database's protective braces,
# which Biber strips, so it cannot match -- and the warning is the assertion.
echo "== highlight-unmatched.tex (an unmatched declaration is reported) =="
if ! runner_latexmk "$out/highlight-unmatched.stdout" -outdir="$out" "highlight-unmatched.tex"; then
  echo "  BUILD FAILED (see $out/highlight-unmatched.log)"
  exit 1
fi
warned="$(biblatex_warning_text "$out/highlight-unmatched.log")"
case "$warned" in
  *"matched no name in the bibliography"*) ;;
  *)
    echo "  NO DIAGNOSTIC: a declaration that matched nothing was silent."
    echo "  That silence is what made issue #541 expensive to find; the build"
    echo "  still exits 0 and the PDF still renders, so nothing else notices."
    exit 1
    ;;
esac
# The message has to name the pair it looked for, or it cannot be acted on: a
# preamble may carry several declarations and only one of them be wrong.
case "$warned" in
  *"family='{Van den Berg}'"*) ;;
  *)
    echo "  THE DIAGNOSTIC DOES NOT NAME THE DECLARATION:"
    echo "    $warned"
    exit 1
    ;;
esac
echo "    $warned"
echo "  the unmatched declaration is reported, and named"

# --------------------------------------------------------------------------
# A DOI wrapped at one of its own hyphens extracts intact (#561).
#
# BibLaTeX lists `-' among the URL break points, so a DOI can end a line on a
# hyphen it already contains. The hyphen is printed, but default-mode pdftotext
# takes a line-final hyphen for a soft hyphen and drops it when it joins the
# lines: `10.9999/example-2026-50355-2' extracted as `10.9999/example-202650355-2'.
# The build is clean throughout, and tests/links cannot see it, because a link
# annotation stores the whole URI wherever the visible text breaks.
#
# The expected value is the database's `doi' field, which
# doi-hyphen-break.expected.txt holds verbatim. It is not an extraction, so
# `--update' leaves it alone: no output of this run can be a source for it.
echo "== doi-hyphen-break.tex (a DOI wrapped at its own hyphen extracts intact) =="
dh="doi-hyphen-break"
if ! runner_latexmk "$out/$dh.stdout" -outdir="$out" "$dh.tex"; then
  echo "  BUILD FAILED (see $out/$dh.log and $out/$dh.blg)"
  exit 1
fi
biber_lines="$(biber_log_scan "$out/$dh.blg")"
case "$?" in
  1) ;;
  0)
    echo "  BIBER WARNINGS/ERRORS:"
    printf '%s\n' "$biber_lines" | sed 's/^/    /'
    exit 1
    ;;
  *) echo "  UNREADABLE BIBER LOG: $out/$dh.blg was not scanned"; exit 1 ;;
esac
# Overfull as well as the font checks: suppressing a break point must not buy
# an intact identifier with a line set into the margin.
unexpected="$(runner_log_scan "$out/$dh.log" '')"
case "$?" in
  1) ;;
  0)
    echo "  UNEXPECTED LATEX LOG LINES:"
    printf '%s\n' "$unexpected" | sed 's/^/    /'
    exit 1
    ;;
  *) echo "  UNREADABLE LOG: $out/$dh.log was not scanned"; exit 1 ;;
esac

# Wrap guard. The assertion below passes trivially for a DOI that fits on one
# line, so first establish from the line-preserving `-layout' output that the
# identifier really is split: the part on the `doi:' line must be a proper
# prefix of the whole. A fixture that stops wrapping fails here, by name,
# rather than reporting a clean extraction of a case it no longer exercises.
#
# Two shapes defeat a plain prefix test, and both were met in a filler sweep.
# A DOI that fits ends its line with the entry's full stop, which is removed
# before comparing. A `doi:' label that ends its own line leaves the head
# empty, which is a prefix of anything while nothing wraps inside the
# identifier, so an empty head is refused outright.
expected_doi="$(cat "$dh.expected.txt")"
doi_head="$(pdftotext -layout -enc UTF-8 "$out/$dh.pdf" - \
  | sed -n 's/.*doi: \([^[:space:]]*\).*/\1/p' | head -n 1)"
doi_head="${doi_head%.}"
echo "    first line of the DOI: [$doi_head]"
case "$expected_doi" in
  "")
    echo "  EMPTY BASELINE: $dh.expected.txt holds no DOI."
    exit 1
    ;;
esac
if [ -z "$doi_head" ]; then
  echo "  THE DOI DOES NOT START ON THE doi: LINE: the label ends its line and"
  echo "  the identifier sits whole on the next, so nothing wraps inside it."
  echo "  Retune the filler in doi-hyphen.bib; do not delete the guard."
  exit 1
fi
case "$expected_doi" in
  "$doi_head")
    echo "  THE DOI NO LONGER WRAPS: it fits on its first line, so this fixture"
    echo "  cannot see the defect. Retune the filler in doi-hyphen.bib until the"
    echo "  break falls inside the identifier again; do not delete the guard."
    exit 1
    ;;
  "$doi_head"?*)
    ;;
  *)
    echo "  THE FIRST DOI LINE IS NOT A PREFIX OF THE DOI: [$doi_head]"
    echo "  Either the fixture changed or the line was not found at all."
    exit 1
    ;;
esac

# The assertion. Join the default-mode lines, as a reader's copy or a text
# pipeline would, and take the identifier out of the joined text. A DOI ends
# before the unit punctuation BibLaTeX appends, so one trailing full stop is
# removed; this DOI has none of its own.
pdftotext -enc UTF-8 "$out/$dh.pdf" - | tr -d '\n' \
  | { grep -oE '10\.9999/[A-Za-z0-9.-]+' || true; } \
  | sed 's/\.$//' > "$out/$dh.got"
runner_compare "$dh.expected.txt" "$out/$dh.got" "$out/$dh.diff"
case "$?" in
  0) ;;
  1)
    echo "  THE EXTRACTED DOI DOES NOT MATCH THE DATABASE:"
    sed 's/^/    /' "$out/$dh.diff"
    echo "  A line-final hyphen the DOI already contains was dropped when"
    echo "  pdftotext joined the lines (issue #561)."
    exit 1
    ;;
  *) echo "  UNCOMPARABLE: $dh.expected.txt is empty, so nothing was compared"; exit 1 ;;
esac
echo "  the wrapped DOI extracts as its doi field: $expected_doi"

# --------------------------------------------------------------------------
# The shipped example rendered its entries (#319).
#
# Four tiers, cheapest first, all derived from the sources so that adding an
# entry to a database never requires editing this check. The first three prove
# Biber succeeded; only the fourth proves LaTeX put the entries on the page,
# which is the distinction #161 taught this repository to make.
#
# Returns 0 when the build rendered every entry its database declares, and 1
# with a diagnosis otherwise. The negative control below calls this same
# function: a control that exercised a different code path would prove nothing.
check_bibliography_render() { # <build-base-without-extension> <bib-path>
  local build="$1" bib="$2" declared rendered labels biber_lines

  # Entry count from the database. The trailing comma requirement excludes
  # @string{k = {v}}, @preamble, and @comment, which declare no entry.
  if [ ! -f "$bib" ]; then
    echo "    database not found: $bib"; return 1
  fi
  declared="$(grep -cE '^[[:space:]]*@[[:alnum:]]+[[:space:]]*\{[^,{}]+,' "$bib")"
  if [ "$declared" -lt 1 ]; then
    echo "    database declares no entries: $bib"
    echo "    (a zero count would let an empty render match, so this is fatal)"
    return 1
  fi

  # Tier 1: Biber's own log.
  biber_lines="$(biber_log_scan "$build.blg")"
  case "$?" in
    1) ;;
    0)
      printf '%s\n' "$biber_lines" | sed 's/^/      /' | head -5
      echo "    Biber reported warnings or errors"; return 1
      ;;
    *) echo "    missing or unreadable Biber log $build.blg"; return 1 ;;
  esac

  # Tier 2: what Biber emitted, before any typesetting. This is the floor that
  # needs no Poppler.
  if [ ! -f "$build.bbl" ]; then
    echo "    missing $build.bbl: Biber wrote no bibliography at all"; return 1
  fi
  rendered="$(grep -c '^[[:space:]]*\\entry{' "$build.bbl")"
  if [ "$rendered" -ne "$declared" ]; then
    echo "    Biber emitted $rendered entries, database declares $declared"
    return 1
  fi

  # Tier 3: LaTeX resolved every citation.
  if grep -qE 'Citation .* undefined|Empty bibliography' "$build.log"; then
    grep -E 'Citation .* undefined|Empty bibliography' "$build.log" \
      | sed 's/^/      /' | head -5
    echo "    LaTeX reported undefined citations or an empty bibliography"
    return 1
  fi

  # Tier 4: the entries reached the page. Labels are read from the PDF's own
  # word geometry and must be exactly 1..N.
  #
  # A label is a word of the shape `N)'. The academic profile carries no phone
  # number today; one written `(555) 123-4567' would extract a word `555)' that
  # matches the shape and would break contiguity here. That fails loudly with
  # the labels listed rather than drifting silently, and the entry-pairing awk
  # above carries the same exposure, so this is consistent rather than novel.
  if ! command -v pdftotext >/dev/null 2>&1; then
    echo "    pdftotext absent: cannot confirm the entries reached the page"
    return 1
  fi
  labels="$(pdftotext -bbox "$build.pdf" - \
    | sed -n 's/.*<word [^>]*>\([0-9]\{1,\})\)<\/word>.*/\1/p' \
    | tr -d ')' | sort -n | tr '\n' ' ')"
  local expected="" i
  for (( i = 1; i <= declared; i++ )); do expected="$expected$i "; done
  if [ "$labels" != "$expected" ]; then
    echo "    rendered entry labels [$labels] do not match expected [$expected]"
    return 1
  fi

  echo "    $declared entries declared, $declared emitted, $declared rendered"
  return 0
}

echo "== examples/academic/cv-bibliography.tex (the shipped example renders its entries) =="
# This guard builds the same source as the `academic-bibliography' Makefile
# target. It writes to its own directory, so the two can run at the same time
# without racing on one set of intermediate files.
example_outdir="$root/build/bibliography-example"
example_build="$example_outdir/cv-bibliography"
mkdir -p "$example_outdir"
# Built from the repository root, as the Makefile's own target does: the example
# writes root-relative include and bibliography paths, and any other working
# directory resolves them only by accident of the search path. -g for the same
# reason as every other build here (#312).
if ! (cd "$root" && runner_latexmk "$out/example-cv-bibliography.stdout" \
      -output-directory=build/bibliography-example \
      examples/academic/cv-bibliography.tex); then
  echo "  EXAMPLE BUILD FAILED (see build/bibliography-example/cv-bibliography.log)"
  exit 1
fi
if ! check_bibliography_render "$example_build" \
     "$root/examples/academic/publications.bib"; then
  echo "  THE SHIPPED EXAMPLE LOST ITS BIBLIOGRAPHY"
  echo "  This is not a formatting difference. The example builds, exits 0, and"
  echo "  ships a PDF; the entries are simply absent. See the diagnosis above."
  exit 1
fi
echo "  the shipped example renders every entry its database declares"

# --------------------------------------------------------------------------
# Negative control (#319). The guard above is only worth having if it
# fires, and the failure it guards is silent by construction, so the control
# has to be committed rather than performed once by hand.
echo "== missing-bibresource.tex (negative control: the guard must fire) =="
control="missing-bibresource"
control_exit=0
latexmk -g -lualatex -interaction=nonstopmode \
  -outdir="$out" "$control.tex" > "$out/$control.stdout" 2>&1 || control_exit=$?
if [ "$control_exit" -eq 0 ]; then
  echo "  latexmk exited 0 on an unresolvable database, as it does today"
else
  echo "  note: latexmk exited $control_exit on an unresolvable database."
  echo "  That is a stricter toolchain than the one this control was written"
  echo "  against; the guard's verdict below is still the assertion."
fi
# The database handed to the guard is the real one, not the missing one the
# control document names. Passing the missing path would short-circuit on the
# guard's own input check, proving only that it notices an absent argument;
# passing a database that declares three entries, against a build that produced
# none, makes it decide on the build's evidence instead.
#
# It fires on the first tier, and that is the correct tier: when the resource
# cannot be resolved, latexmk never runs Biber at all, so the absent .blg *is*
# the signature of this defect. The later tiers cover narrower failures — Biber
# ran but emitted fewer entries, or LaTeX did not place them — which cannot be
# reached from here. An empty-but-present database was tried as a way to reach
# them and is not silent at all: latexmk exits 12 and no PDF is produced, so it
# is not the failure this guard exists for.
if check_bibliography_render "$out/$control" "$here/publications.bib" \
   > "$out/$control.guard" 2>&1; then
  echo "  NEGATIVE CONTROL DID NOT FIRE: the guard passed a document whose"
  echo "    bibliography cannot have rendered, so it can no longer see the"
  echo "    defect it exists for. Do not relax it."
  sed 's/^/    /' "$out/$control.guard"
  exit 1
fi
echo "  negative control fired: the guard rejects an unresolvable database"
sed 's/^/    /' "$out/$control.guard"
