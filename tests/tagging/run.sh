#!/usr/bin/env bash
# run.sh -- tagged-PDF structure, extraction, and PDF/UA-2 validation checks.
#
# #28 established the structural half of this suite: semantic
# headings/lists/paragraphs/links, artifact-marked decoration and pagination,
# logical extraction order, an absent structure tree when tagging is not
# requested, and equivalent tagged/untagged word geometry.
#
# #77 adds the release gates that #28 deliberately deferred:
#
#   * PDF/UA-2 validation. Each profile has a *-ua2.tex variant that shares the
#     body include and only adds pdfstandard=ua-2, so a veraPDF result here
#     describes the same output the structural checks assert on.
#   * A three-extractor matrix. Poppler, MuPDF, and Apple PDFKit each impose
#     their own line structure on multi-column entry headers, so each keeps its
#     own committed baseline rather than sharing one. Agreement across three
#     independent implementations is what makes "reading order is preserved" a
#     claim about the PDF rather than about one library's heuristics.
#   * A toolchain record, because a validation result is only meaningful
#     alongside the versions that produced it.
#
# #302 adds a check that is not an extraction check at all. All three
# extractors above rebuild words from glyph geometry, which makes the entire
# matrix blind to two pieces of content separated by nothing but positioning
# glue. structure-text.pl decodes the marked-content runs from the content
# stream instead, consulting no coordinate, so what it reports is the logical
# text of a structure element. It needs no tool beyond Perl, so unlike the
# gates below it never skips.
#
# Screen-reader review (VoiceOver, NVDA) stays manual and is NOT run here; see
# tests/README.md "Screen-reader reading-order checks".
#
# Scope: these fixtures validate four named artifacts. Passing them is not a
# PDF/UA, WCAG, accessibility, or ATS conformance claim for arbitrary user
# documents.
#
# Requirements: lualatex, pdftotext, and pdfinfo (Poppler) are required.
# veraPDF, MuPDF (mutool), Biber, and PDFKit (macOS) gates are skipped with a
# notice when unavailable, and the closing summary lists exactly which gates
# did not run.
#
# Regenerate extraction baselines intentionally with:  ./run.sh --update
#
# Usage:
#   ./run.sh                    every fixture group — the full suite (CI adds --jobs N)
#   ./run.sh <pattern>          only the fixture groups matching <pattern>
#   ./run.sh --list [<pattern>] print the selection and compile nothing
#   ./run.sh --update [<pat>]   regenerate the selected baselines
#
# or, through the Makefile:  make tagging FIXTURE=<pattern>
#
# The selectable unit is the fixture GROUP, not the .tex file (#367).
#
# A group is a base fixture plus the companions that mean nothing on their own:
# `<group>-untagged.tex', which exists to be compared against the tagged build,
# and `<group>-ua2.tex', which shares the group's `<group>-body.inc.tex' so a
# veraPDF verdict describes the same output the structural checks assert on.
# check_untagged and check_visual_equivalence are claims about the *pair*, so a
# selection that could separate the members would let a run assert less than it
# appears to. Twelve groups are backed by 37 .tex files for that reason, which
# is also why tests/lint/run-fixture-filter.sh cannot hold this suite to the
# name-per-file universe check it applies to the other four.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

# Extracted-text guards that answer "could not check" apart from "absent"
# (#398).
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"

# Which profile gets which assertion, and the values they expect:
# assertions.txt, read once here (#781). A table that names a fixture no
# longer on disk stops the run before any build, so a renamed profile cannot
# quietly lose its assertions.
# shellcheck source=tests/lib/assertions.sh
. "$root/tests/lib/assertions.sh"
assertions_load "$here/assertions.txt" "$here" section-roles lists sections \
  heading-title identity-title title-line running-title running-label \
  inline-join separator || exit 2

export TEXINPUTS="$here:$root:${TEXINPUTS:-}"
# The BibLaTeX feasibility fixture reuses the committed bibliography fixture's
# database rather than duplicating it.
export BIBINPUTS="$root/tests/bibliography:${BIBINPUTS:-}"

# Fixture-group selection (#367), the interface #359 gave the other
# four runners. The pattern is a shell glob matched anywhere in the group name,
# so `cv' behaves as a substring search and `resume-*' anchors at the start; it
# is left unquoted in the `case' below for exactly that reason.
#
# With no pattern every group runs and nothing about this suite has changed —
# that is the invocation CI and `make check' make, and the one the closing line
# must stay byte-identical for.
#
# A pattern selecting nothing exits nonzero rather than reporting a clean run.
# Every assertion here is made per fixture, so a run with no fixtures passes all
# of them and is indistinguishable from a suite that checked something.
#
# `--update' composes with a pattern, as the extraction runner's does: a
# baseline regeneration should rewrite only the baselines the change was meant
# to move.
#
# Fixture-group concurrency (#390) is opt-in through `--jobs N`, which
# `make tagging JOBS=N` passes through. With no `--jobs`, or `--jobs 1`, this
# runner takes the serial path below and is the suite it has always been.
fixture_filter=""
list_only=0
list_units_only=0
update=0
jobs=1
while [ "$#" -gt 0 ]; do
  case "$1" in
    --update) update=1; shift ;;
    --list)   list_only=1; shift ;;
    # The units the drivers would dispatch: exactly the selectable groups.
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

# The five profiles driven by the shared loop, then the standalone groups in the
# order they run. This array is the suite's fixture universe: `--list' prints it,
# every block below is gated on it, and tests/lint/run-fixture-filter.sh asserts
# it against the .tex files on disk in both directions.
profiles=(resume cv letter academic-letter statement)
groups=(
  "${profiles[@]}"
  resume-contact-labels
  resume-entrymeta-inline
  resume-entrymeta-leader
  resume-section-entrymeta
  resume-linkdecoration
  resume-default-medium
  letter-recipient-address
  resume-header-note
  cv-subsection
  cv-publication-numbering
  resume-displaydoctitle-off
  cv-skipped-level
  statement-context-only
  statement-application-id-only
  biblatex-ua2
)

selected=()
for group in "${groups[@]}"; do
  if [ -z "$fixture_filter" ]; then
    selected+=("$group")
  else
    case "$group" in
      *$fixture_filter*) selected+=("$group") ;;
    esac
  fi
done

if [ "${#selected[@]}" -eq 0 ]; then
  echo "NO FIXTURE MATCHES '$fixture_filter' (of ${#groups[@]} in $here)."
  echo "  ./run.sh --list  prints every available fixture group name."
  exit 1
fi

if [ "$list_only" -eq 1 ] || [ "$list_units_only" -eq 1 ]; then
  # Identical lists on purpose: every unit this runner dispatches is one
  # selectable group, so `--list-units` differing from `--list` would itself be
  # the bug the lint's dispatch check exists to catch.
  printf '%s\n' "${selected[@]}"
  exit 0
fi

work="${TMPDIR:-/tmp}/careerdossier-tagging-$$"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work"

# veraPDF reports are evidence and are retained as CI artifacts, never
# committed. Default inside the repository so `make tagging` leaves them where
# the workflow can upload them; .gitignore excludes the directory.
reports="${CDOSSIER_TAGGING_REPORTS:-$here/reports}"
mkdir -p "$reports"

group_selected() {
  local group
  for group in ${selected[@]+"${selected[@]}"}; do
    [ "$group" = "$1" ] && return 0
  done
  return 1
}

# Appended to the closing verdict so a filtered run can never be read as a full
# one. Empty for a full run, which keeps that line byte-identical to before.
scope_note=""
if [ -n "$fixture_filter" ]; then
  scope_note=" (filter '$fixture_filter': ${#selected[@]} of ${#groups[@]} fixture groups — NOT a full run)"
  echo "filter '$fixture_filter': ${#selected[@]} of ${#groups[@]} fixture groups selected"
  echo
fi

fail=0
skipped=()
# Groups that were selected and then ran nothing at all, because the only gate
# they have is unavailable here. Without this a scoped run that selected one
# such group would print the same closing line as a scoped run that checked it
# (#367). Populated only under a filter: unfiltered, a gate that did not
# run is already named in `skipped', and adding a second notice there would
# change the full-run output this change is required to leave alone.
gated_out=()

for command in lualatex pdftotext pdfinfo; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "MISSING required command: $command"
    exit 1
  fi
done

# Optional gates. Probe once rather than per fixture.
have_verapdf=0
if command -v verapdf >/dev/null 2>&1; then
  have_verapdf=1
else
  skipped+=("veraPDF PDF/UA-2 validation (verapdf not installed)")
fi

# veraPDF is the one gate here that runs on a JVM, and the JVM does not read
# $TMPDIR: on Darwin it asks confstr(_CS_DARWIN_USER_TEMP_DIR) for the per-user
# temp directory directly. Under a restricted sandbox that directory is denied,
# and veraPDF dies in its own static initialiser before validating anything:
#
#   Caused by: java.nio.file.FileSystemException:
#     /var/folders/…/T/7478532095515290837: Operation not permitted
#
# Every `verapdf` call below then fails, and the runner reports each fixture as
# `failed veraPDF UA-2 validation` — eleven validation verdicts from a validator
# that never started, which is this repository's characteristic failure wearing
# its other face: not a hollow pass but a hollow failure. Point the JVM at the
# temp directory the rest of this suite already uses ($work is under it), so the
# verdicts come from a validator that ran.
#
# Appended rather than assigned, so a caller's own _JAVA_OPTIONS survives; the
# JVM applies the last occurrence of a repeated -D. It splits the variable on
# whitespace, so a temp path containing a space would arrive as two unparsable
# options and reintroduce the failure this prevents — left alone in that case,
# which is no worse than before and is not silent, since the JVM's startup error
# still names the directory.
if [ "$have_verapdf" -eq 1 ]; then
  jvm_tmpdir="${TMPDIR:-/tmp}"
  case "$jvm_tmpdir" in
    *[[:space:]]*)
      echo "note: TMPDIR contains whitespace; not setting veraPDF's java.io.tmpdir."
      echo "      Under a restricted sandbox veraPDF may fail to start."
      echo
      ;;
    *)
      export _JAVA_OPTIONS="${_JAVA_OPTIONS:+$_JAVA_OPTIONS }-Djava.io.tmpdir=$jvm_tmpdir"
      ;;
  esac
fi

have_mutool=0
if command -v mutool >/dev/null 2>&1; then
  have_mutool=1
else
  skipped+=("MuPDF extraction, the page-two artifact count, and the bare-artifact guards on contact labels and link decoration (mutool not installed)")
fi

# PDFKit is the consumer path behind Preview, Quick Look, Spotlight, Safari, and
# macOS copy/paste. macOS only.
have_pdfkit=0
if [ "$(uname -s)" = Darwin ] && command -v osascript >/dev/null 2>&1; then
  have_pdfkit=1
else
  skipped+=("PDFKit extraction (not macOS, or osascript missing)")
fi

have_biber=0
if command -v biber >/dev/null 2>&1 && command -v latexmk >/dev/null 2>&1; then
  have_biber=1
else
  skipped+=("tagged-BibLaTeX feasibility fixture (biber or latexmk missing)")
fi

# MuPDF drops blank lines on top of runner_normalize.
#
# mutool's blank-line placement inside a two-column entry header is version and
# platform dependent: 1.24.9 on macOS emits one between the dates and the
# organization, while the build in Debian's mupdf-tools does not. Word sequence,
# Unicode, and order are identical either way — that difference was the only one
# between local and CI output when this suite first ran on Linux.
#
# MuPDF's job in this matrix is to be an independent opinion on reading order,
# so pinning its exact vertical whitespace would assert a property of the
# extractor build rather than of the PDF. Line content and line order stay fully
# asserted; only empty lines are dropped. Poppler's baseline keeps its blank
# lines and continues to pin exact spacing.
normalize_mupdf() {
  runner_normalize | sed -E 's/[[:space:]]+$//' | grep -v '^[[:space:]]*$'
}

record_failure() {
  echo "  FAIL: $1"
  fail=1
}

# The two polarities of an extracted-text assertion, in this runner's idiom
# (#398). Both treat "the check could not be performed" as a failure of
# their own rather than folding it into a verdict, and say which it was.
#
# require_text is the branch whose old spelling produced the hollow *failure*
# #398 reported. forbid_text is the branch that produced the hollow *pass*: a
# check that could not run reported no violation, and the fixture went green
# having asserted nothing about the page.
require_text() { # <text> <needle> <what is missing when it is absent>
  text_contains "$1" "$2"
  case "$?" in
    0) return 0 ;;
    1) record_failure "$3" ;;
    *) record_failure "UNCHECKABLE — $3 — the text was never extracted" ;;
  esac
  return 1
}

require_text_line() { # <text> <whole line> <what is missing when it is absent>
  text_contains_line "$1" "$2"
  case "$?" in
    0) return 0 ;;
    1) record_failure "$3" ;;
    *) record_failure "UNCHECKABLE — $3 — the text was never extracted" ;;
  esac
  return 1
}

forbid_text() { # <text> <needle> <what is wrong when it is present>
  text_contains "$1" "$2"
  case "$?" in
    1) return 0 ;;
    0) record_failure "$3" ;;
    *) record_failure "UNCHECKABLE — $3 — the text was never extracted" ;;
  esac
  return 1
}

forbid_match() { # <text> <ere> <what is wrong when it matches>
  text_matches "$1" "$2"
  case "$?" in
    1) return 0 ;;
    0) record_failure "$3" ;;
    *) record_failure "UNCHECKABLE — $3 — the text was never extracted" ;;
  esac
  return 1
}

# A validation result without the toolchain that produced it is not reviewable
# evidence. #77 requires these versions be recorded with the results.
record_toolchain() {
  {
    echo "# CareerDossierTeX tagging-validation toolchain record"
    echo "date-utc: $(date -u +'%Y-%m-%dT%H:%M:%SZ')"
    echo "os:       $(uname -sr)"
    echo "commit:   $(git -C "$root" rev-parse HEAD 2>/dev/null || echo unavailable)"
    echo
    echo "## engine"
    lualatex --version 2>&1 | head -2
    echo
    echo "## LaTeX format and tagging support"
    for package in pdfmanagement-testphase.sty tagpdf.sty; do
      path="$(kpsewhich "$package" 2>/dev/null)"
      if [ -n "$path" ]; then
        echo "$package -> $path"
        grep -A1 -m1 'ProvidesExplPackage' "$path" 2>/dev/null || true
      else
        echo "$package -> NOT-FOUND"
      fi
    done
    echo
    echo "## validators and extractors"
    if [ "$have_verapdf" -eq 1 ]; then
      verapdf --version 2>/dev/null | grep -i '^veraPDF' || echo "verapdf: version unreported"
    else
      echo "verapdf: NOT-INSTALLED"
    fi
    pdftotext -v 2>&1 | head -1
    if [ "$have_mutool" -eq 1 ]; then
      echo "mutool version $(mutool -v 2>&1 | head -1 | sed 's/^mutool version //')"
    else
      echo "mutool: NOT-INSTALLED"
    fi
    if [ "$have_pdfkit" -eq 1 ]; then
      echo "PDFKit: available (macOS $(sw_vers -productVersion 2>/dev/null || echo unknown))"
    else
      echo "PDFKit: unavailable on this platform"
    fi
    if [ "$have_biber" -eq 1 ]; then
      biber --version 2>&1 | head -1
    else
      echo "biber: NOT-INSTALLED"
    fi
  } | tee "$reports/toolchain.txt"
  echo
}

compile_fixture() {
  local source="$1" job="$2"
  local pass unexpected
  runner_lualatex 2 "$work/$job.stdout" -output-directory="$work" \
    -jobname="$job" "$here/$source"
  pass=$?
  if [ "$pass" -ne 0 ]; then
    record_failure "$source did not compile on pass $pass (see $work/$job.stdout)"
    return 1
  fi

  unexpected="$(runner_log_scan "$work/$job.log" \
    'Neither unicode-math nor lua-unicode-math' 'Undefined control sequence')"
  case "$?" in
    1) ;;
    0)
      record_failure "$source produced unexpected log diagnostics"
      printf '%s\n' "$unexpected" | sed 's/^/    /'
      return 1
      ;;
    *)
      record_failure "$source left no log to scan (see $work/$job.stdout)"
      return 1
      ;;
  esac
}

# The number of structure elements named exactly $1 in the PDF $2.
#
# The names asserted below are LaTeX's own, as the pinned TeX Live spells them
# (#854): a heading is `section-heading', `subsection-heading', or
# `subsubsection-heading'; the division a heading opens takes the level's bare
# name, `subsection' or `subsubsection'; and paragraph text is `text-block'. A
# bare name is a prefix of its heading's name, so tagpdf's `/S /<name> /NS'
# spelling is matched with the space after the name: `/S /subsection ' is the
# division and never the heading. These names move with TeX Live, and the next
# digest bump updates them, with the structure baselines, in its own pull
# request.
count_struct() {
  grep -oaF "/S /$1 " "$2" | wc -l | tr -d '[:space:]'
}

# The number of divisions in the PDF $1, at any of the three heading levels.
count_divisions() {
  echo $(( $(count_struct section "$1") \
    + $(count_struct subsection "$1") \
    + $(count_struct subsubsection "$1") ))
}

check_structure() {
  local base="$1"
  local pdf="$work/$base.pdf"

  grep -qa 'StructTreeRoot' "$pdf" || record_failure "$base has no structure tree"
  grep -qa '/S /Link' "$pdf" || record_failure "$base has no semantic Link"
  grep -qaF '/S /text-block ' "$pdf" || record_failure "$base has no semantic paragraph text"
  grep -qa '/Artifact<</Type /Layout>> BDC' "$pdf" \
    || record_failure "$base has no Layout artifact"

  if assertions_has "$base" section-roles; then
    grep -qaF '/S /section-heading ' "$pdf" \
      || record_failure "$base has no semantic section heading"
    grep -Fqa '/section-heading [/H1' "$pdf" \
      || record_failure "$base section is not role-mapped to H1"
  fi

  if assertions_has "$base" lists; then
    grep -qa '/S /itemize' "$pdf" || record_failure "$base has no semantic list"
    grep -qa '/S /item ' "$pdf" || record_failure "$base has no semantic list item"
    grep -qa '/S /itembody' "$pdf" || record_failure "$base has no semantic list-item body"
  fi

  check_heading_hierarchy "$base" "$pdf"
  check_section_divisions "$base" "$pdf"
  check_identity_title "$base" "$pdf"
}

# A heading element records that some words are a heading (#268). It does
# not record where the section it names begins or ends -- that is the enclosing
# `Sect' division, and without one every heading and every paragraph is a flat
# sibling with nothing tying content to the heading that introduces it.
#
# veraPDF UA-2 passes either way, so this count is the only thing that sees it.
# Before the fix, resume and CV emitted zero divisions around two headings each
# while the statement, which keeps the kernel's `\@startsection', emitted two.
#
# The expected number is per profile and is stated rather than derived, so a
# fixture that loses a section fails here instead of quietly lowering the bar.
# LaTeX names a division after the level of the heading that opens it, and
# role-maps it to `Sect'; count_struct, above, says why the count is exact.
check_section_divisions() {
  local base="$1" pdf="$2"
  local expected sections title

  # Two for resume, CV, and statement; none for the letters, which are
  # continuous prose with no sectioning at all.
  expected="$(assertions_get "$base" sections)" || return

  sections="$(count_divisions "$pdf")"
  [ "$sections" -eq "$expected" ] \
    || record_failure \
      "$base has $sections Sect division(s) around its section headings, expected $expected"

  # Each heading must record its own text as the element's `/T', as the
  # statement's kernel headings already do -- a division that encloses the
  # right content but names nothing would otherwise pass the count above.
  #
  # A PDF text string is stored as UTF-16BE hex with a byte-order mark, not as
  # readable characters, so the expected form is encoded rather than written
  # out; grepping for the plain words would match nothing and pass vacuously.
  while IFS= read -r title; do
    check_heading_title "$base" "$pdf" "$title"
  done < <(assertions_get "$base" heading-title)
}

# The identity heading is the document's /H1 -- it outranks every
# section heading in every family -- so it must carry a title at least as much
# as the headings beneath it do (#305). #268 gave section headings their `/T' and left
# the identity without one, which is the inconsistency this closes.
#
# The name is asserted per profile from the fixture's own `name' field rather
# than from a shared constant, so a fixture that changes its name fails here
# instead of silently checking someone else's string. The letters carry no
# section heading at all, which makes their identity the only titled element in
# the document and this the only check that sees it.
check_identity_title() {
  local base="$1" pdf="$2"
  local name title

  name="$(assertions_get "$base" identity-title)" || return

  check_heading_title "$base" "$pdf" "$name"

  # The statement's title line is a depth-2 heading of its own, rendered by the
  # class rather than by \CDossierSection, so it needs naming separately.
  while IFS= read -r title; do
    check_heading_title "$base" "$pdf" "$title"
  done < <(assertions_get "$base" title-line)
}

check_heading_title() {
  local base="$1" pdf="$2" title="$3"
  local hex

  hex="$(perl -e 'use Encode; print uc unpack("H*", encode("UTF-16", $ARGV[0]))' "$title")"
  grep -Fqa "/T <$hex>" "$pdf" \
    || record_failure "$base does not record '$title' as its heading element's title"
}

# The document identity (the name) is depth 1 of the shared
# heading primitive -- the kernel's dflt namespace maps that depth to `/H1' --
# so it must be the document's *only* `/H1', and it must outrank every other
# heading (#267). Every one of the five named profiles carries exactly one `/S
# /section-heading' element (the name); a resume/CV/statement section heading
# is `/S /subsection-heading' (`/H2') and a statement subsection would be `/S
# /subsubsection-heading' (`/H3'). count_struct matches each name exactly, so a
# plain count is enough to catch both a missing identity heading and a skipped
# level.
check_heading_hierarchy() {
  local base="$1" pdf="$2"
  local h1 h2 h3

  h1="$(count_struct section-heading "$pdf")"
  h2="$(count_struct subsection-heading "$pdf")"
  h3="$(count_struct subsubsection-heading "$pdf")"

  [ "$h1" -eq 1 ] \
    || record_failure "$base has $h1 /H1-mapped heading(s) (the identity name), expected exactly 1"
  if [ "$h3" -gt 0 ] && [ "$h2" -eq 0 ]; then
    record_failure "$base has an /H3-mapped heading with no /H2 beneath /H1 -- a skipped level"
  fi
}

# The record classes' second heading level, as the structure tree
# sees it (#337). check_heading_hierarchy above states the rule this enforces — an /H3
# with no /H2 is a skipped level — but every fixture that runs it has zero /H3
# elements, so its `h3 > 0' branch has never been reached by anything. This is
# the fixture that reaches it, and it asserts the positive form rather than the
# absence of a violation.
#
# Three counts, because the failures they separate are different. A subsection
# that reused depth 2 gives the right total heading count and the wrong shape; a
# subsection that opened no division encloses nothing; and a subsection whose
# division replaced its parent's rather than nesting inside it leaves the section
# count short. The fixture has two sections and three subsections, so the five
# divisions are what nesting produces and four is what replacement produces.
check_subsection_hierarchy() {
  local base="$1"
  local pdf="$work/$base.pdf"
  local h1 h2 h3 sections

  h1="$(count_struct section-heading "$pdf")"
  h2="$(count_struct subsection-heading "$pdf")"
  h3="$(count_struct subsubsection-heading "$pdf")"
  sections="$(count_divisions "$pdf")"

  [ "$h1" -eq 1 ] \
    || record_failure "$base has $h1 /H1-mapped heading(s) (the identity name), expected exactly 1"
  [ "$h2" -eq 2 ] \
    || record_failure "$base has $h2 /H2-mapped section heading(s), expected 2"
  [ "$h3" -eq 3 ] \
    || record_failure "$base has $h3 /H3-mapped subsection heading(s), expected 3"
  [ "$sections" -eq 5 ] \
    || record_failure \
      "$base has $sections Sect division(s) around 2 sections and 3 subsections, expected 5"

  grep -Fqa '/subsubsection-heading [/H3' "$pdf" \
    || record_failure "$base subsection is not role-mapped to H3"

  check_heading_title "$base" "$pdf" 'Conference Papers'
}

check_two_page_furniture() {
  local base="$1"
  local pdf="$work/$base.pdf"
  local pages page_one page_two running_label running_title

  pages="$(pdfinfo "$pdf" | awk '/^Pages:/ { print $2 }')"
  if [ "$pages" -ne 2 ]; then
    record_failure \
      "$base must have exactly two pages for continuation-furniture coverage (got $pages)"
    return
  fi

  page_one="$(text_page "$pdf" 1)"
  page_two="$(text_page "$pdf" 2)"
  require_text_line "$page_one" "Page 1 of 2" "$base page one has no folio"

  running_label="$(assertions_get "$base" running-label)"
  running_title="$(assertions_get "$base" running-title)"
  if [ -n "$running_label" ] && [ -n "$running_title" ]; then
    require_text "$page_two" "$running_title" \
      "$base page two has no running header"
    require_text "$page_two" "$running_label" \
      "$base page two has no running label"
    require_text_line "$page_two" "Page 2 of 2" \
      "$base page two has no folio"
  fi

  # Over the whole running-header line, not the bare label. The resume's label
  # is a substring of its own identity name -- page one opens with `Tagged
  # Industry Resume' -- so a bare-label assertion reports ordinary page-one body
  # text as leaked furniture (#543). The header emits title and label as one
  # unit, so the line is what a leak would actually put on page one.
  forbid_text "$page_one" "$running_title – $running_label" \
    "$base page one unexpectedly carries its running header"
}

# The `screen' counterpart of the checks above (#327): a two-page document
# with no folio on either page and no running header on page two. Asserting an
# absence, so the page count is required first and every text guard treats a
# page it could not read as a failure, not as a clean page.
check_two_page_no_furniture() { # <base> <running-header line>
  local base="$1" header="$2"
  local pdf="$work/$base.pdf"
  local pages page_one page_two

  pages="$(pdfinfo "$pdf" | awk '/^Pages:/ { print $2 }')"
  if [ "$pages" -ne 2 ]; then
    record_failure \
      "$base must have exactly two pages for its no-furniture coverage (got $pages)"
    return
  fi

  page_one="$(text_page "$pdf" 1)"
  page_two="$(text_page "$pdf" 2)"
  forbid_match "$page_one" 'Page [0-9]+ of [0-9]+' "$base page one carries a folio"
  forbid_match "$page_two" 'Page [0-9]+ of [0-9]+' "$base page two carries a folio"
  forbid_text "$page_two" "$header" "$base page two carries a running header"
}

# count_text_artifacts <pdf> <page>
#
# Prints the number of bare `/Artifact BMC' blocks on the page that contain a
# text object. A tagged page also holds empty ones, which are not counted.
# Prints nothing and returns 2 when mutool could not read the page: 0 is a
# passing count for some callers, so it must never stand for a failed read.
count_text_artifacts() {
  local stream
  stream="$work/$(basename "$1" .pdf)-page$2.stream"
  mutool show "$1" "pages/$2/Contents" >"$stream" 2>/dev/null || return 2
  [ -s "$stream" ] || return 2
  awk '
    /^\/Artifact BMC$/ { in_artifact = 1; next }
    in_artifact && /^BT$/ { count++; in_artifact = 0; next }
    in_artifact && /^EMC$/ { in_artifact = 0 }
    END { print count + 0 }
  ' "$stream" || return 2
}

check_page_two_artifact_stream() { # <base> [<expected text artifacts>]
  local base="$1"
  local expected="${2:-2}"
  local text_artifacts

  [ "$have_mutool" -eq 1 ] || return

  # `medium=print' puts two on page two, the running header and the folio;
  # `screen' puts none.
  if ! text_artifacts="$(count_text_artifacts "$work/$base.pdf" 2)"; then
    record_failure "$base page two's content stream could not be read"
    return
  fi

  if [ "$expected" -eq 2 ]; then
    [ "$text_artifacts" -eq 2 ] \
      || record_failure \
        "$base page two must artifact-mark its header and folio (found $text_artifacts text artifacts)"
  else
    [ "$text_artifacts" -eq "$expected" ] \
      || record_failure \
        "$base page two must have $expected text artifact(s) (found $text_artifacts)"
  fi
}

# Tagged + labelled contact line (#125).
#
# The contract in careerdossier-components.sty is that a contact label and an
# unlinked contact value are meaningful content that must reach the structure
# tree, while the " | " separator between items is a layout artifact. veraPDF
# cannot decide this: an artifact is structurally legal, so text wrongly marked
# as one still validates. This check is what distinguishes the two.
#
# It decides by exhaustion rather than by decoding glyph codes. The fixture is
# deliberately one page, so it carries no folio and no running header and has no
# legitimate text furniture. Separators are emitted as /Artifact<</Type /Layout>>
# BDC, which is a different operator from the bare /Artifact BMC counted here.
# Any text object inside a bare artifact on that page is therefore real content
# that assistive technology has been told to skip.
#
# This is the regression that #158 introduced and that shipping v0.6.0 would
# otherwise have carried: every unlinked contact item -- phone, location, and
# every contact label -- was emitted as a bare artifact.
check_contact_label_tagging() {
  local base="$1"
  local pdf="$work/$base.pdf"
  local pages extracted text_artifacts

  pages="$(pdfinfo "$pdf" | awk '/^Pages:/ { print $2 }')"
  if [ "$pages" -ne 1 ]; then
    record_failure \
      "$base must stay one page so the artifact count has no page furniture in it (got $pages)"
    return
  fi

  grep -qa 'StructTreeRoot' "$pdf" || record_failure "$base has no structure tree"

  extracted="$(text_extract "$pdf")"
  require_text "$extracted" 'Email: ' \
    "$base lost its Email label in extraction"
  require_text "$extracted" 'Phone: ' \
    "$base lost its Phone label in extraction"
  # website is absent from the fixture: no orphan label, no stray separator.
  forbid_text "$extracted" 'Website:' \
    "$base emitted an orphan Website label for an absent field"
  forbid_match "$extracted" '\|[[:space:]]*$|^[[:space:]]*\|' \
    "$base has a stray separator at a contact-line edge"

  if [ "$have_mutool" -eq 1 ]; then
    if ! text_artifacts="$(count_text_artifacts "$pdf" 1)"; then
      record_failure "$base page one's content stream could not be read"
    elif [ "$text_artifacts" -ne 0 ]; then
      record_failure \
        "$base marks $text_artifacts text run(s) as bare artifacts; contact labels and unlinked values must be content"
    fi
  fi

  # Record the roles this fixture actually produced, so the claim above is
  # reviewable against observed output rather than assumption.
  grep -oa '/S */[A-Za-z0-9-]*' "$pdf" | sort | uniq -c | sort -rn \
    >"$reports/$base-structure.txt"
  echo "  RECORDED: structure roles (report: $base-structure.txt)"
}

# Underlined link text under `medium=screen' (#278).
#
# The decoration is drawn by ulem, and \uline reboxes what it underlines. Boxed
# text under tagging is exactly how the v0.6.0 regression of #161
# happened: the run became a bare /Artifact, invisible to assistive technology,
# while veraPDF validated it and all three extractors read it back intact. So
# neither veraPDF nor the extraction matrix can be the guard here.
#
# Two assertions, and the second is the one that would have caught #161:
#
#   1. The anchor text reaches the structure tree as content. check_structure_text
#      pins the full decoded run set; this names the decorated run specifically,
#      so a diff that loses it cannot be waved through by regenerating a baseline.
#   2. No text object sits inside a bare /Artifact BMC. The fixture is one page
#      and `medium=screen' emits no furniture at all, so it has no legitimate
#      text artifact of any kind — the count must be exactly zero. The " | "
#      contact separators are /Artifact<</Type /Layout>> BDC, a different
#      operator, and are not counted.
check_link_decoration_tagging() {
  local base="$1"
  local anchor="$2"
  local pdf="$work/$base.pdf"
  local got="$work/$base.structure.got"
  local pages text_artifacts

  pages="$(pdfinfo "$pdf" | awk '/^Pages:/ { print $2 }')"
  if [ "$pages" -ne 1 ]; then
    record_failure \
      "$base must stay one page so the artifact count has no page furniture in it (got $pages)"
    return
  fi

  grep -qa 'StructTreeRoot' "$pdf" || record_failure "$base has no structure tree"

  if [ -s "$got" ]; then
    if grep -Fq "$anchor" "$got"; then
      echo "  VERIFIED: underlined anchor text '$anchor' is structure content"
    else
      record_failure \
        "$base structure text has no '$anchor': the underlined anchor text is not reaching the structure tree"
    fi
  fi

  if [ "$have_mutool" -eq 1 ]; then
    if ! text_artifacts="$(count_text_artifacts "$pdf" 1)"; then
      record_failure "$base page one's content stream could not be read"
    elif [ "$text_artifacts" -eq 0 ]; then
      echo "  VERIFIED: no text run is a bare artifact (issue #161 hazard)"
    else
      record_failure \
        "$base marks $text_artifacts text run(s) as bare artifacts; underlined link text must stay content"
    fi
  fi
}

# Structure-element text (#302).
#
# Every other extraction check below asks an extractor what the page says, and
# Poppler, MuPDF, and PDFKit all rebuild words and lines from glyph *geometry*.
# That makes the whole matrix blind to one class of defect: two pieces of
# content separated by nothing but positioning glue. `\hfill' and `\\' move the
# pen by an absolute coordinate jump and emit no character, so an entry
# heading's title and dates landed in one marked-content run as the literal
# string `Engineer2024-2026' -- while every baseline here stayed green, because
# Poppler sees the horizontal gap and splits the two onto separate lines
# anyway. A consumer that reads the structure tree's own text gets the glued
# string; the suite never saw it.
#
# structure-text.pl decodes the content stream directly and consults no
# coordinate at all, so what it prints is exactly what such a consumer reads.
#
# There are two assertions here and they fail for different reasons on purpose.
# The committed baseline pins every run, so any change to the tagged text is
# visible; the explicit separator assertions state the invariant in words, so
# the specific defect cannot be waved through by regenerating a baseline. A
# baseline is only as good as the review of its diff, and this defect is a
# single missing space.
check_structure_text() {
  local base="$1"
  local pdf="$work/$base.pdf"
  local got="$work/$base.structure.got"
  local expected="$here/$base.structure.txt"

  if ! perl "$here/structure-text.pl" "$pdf" >"$got" 2>"$got.err"; then
    record_failure "$base structure-element text could not be decoded"
    sed 's/^/    /' "$got.err"
    return
  fi

  check_one_extractor "$base" "structure text" "$expected" "$got"
}

# Assert that a decoded run contains a real separator between two cells whose
# only visual separation is glue. The glued form is named explicitly rather
# than derived, so the failure message says what went wrong.
#
# Arguments: base, then "separated form|glued form" pairs.
check_structure_text_separators() {
  local base="$1"; shift
  local got="$work/$base.structure.got"
  local pair separated glued

  [ -s "$got" ] || return

  for pair in "$@"; do
    separated="${pair%%|*}"
    glued="${pair##*|}"
    if grep -Fq "$glued" "$got"; then
      record_failure \
        "$base structure text contains '$glued': the two cells are glued together with no separator"
    elif ! grep -Fq "$separated" "$got"; then
      record_failure \
        "$base structure text has neither '$separated' nor the glued form; the fixture changed"
    fi
  done
}

# The entry-heading form of the assertion above (#230, #767).
#
# It needs its own function because each cell of an entry heading is its own
# structure element, under every `entrymeta' value (#767), so `Engineer 2024-2026'
# decodes as the two runs `Engineer ' and `2024-2026' rather than as one. The
# per-line grep above would therefore find neither the separated form nor the
# glued one and report the fixture as changed, which is not what happened. So
# the runs are concatenated in document order first, which is exactly what a
# consumer reading the structure tree's logical text does, and the assertions
# are made against that string.
#
# Three forms per join, and all three are named rather than derived, because
# each fails for a different reason. The barred form may be empty, for a
# `column' heading, whose join has no mark:
#
#   separated  what the joined text must be — and it is character-for-character
#              what the `column' form of the same heading produces, which is the
#              claim `entrymeta' rests on: it moves ink, not structure.
#   glued      #302 all over again. It would mean the leading space is not
#              reaching the content stream as a real U+0020, so the two cells
#              arrive as one word.
#   barred     the `|' itself reaching the structure tree. It would mean the
#              mark is being emitted as content rather than as a layout
#              artifact, and assistive technology would announce a vertical bar
#              between an entry's title and its dates.
#
# Fields are delimited by `::' rather than by `|', which is the delimiter the
# function above uses: the barred form contains a literal `|'.
#
# Arguments: base, then "separated::glued::barred" triples.
check_structure_text_inline_joins() {
  local base="$1"; shift
  local got="$work/$base.structure.got"
  local joined="$work/$base.structure.joined"
  local triple separated glued barred rest

  [ -s "$got" ] || return

  # Field 4 is the decoded text of one structure element. Concatenated with
  # nothing between them, in file order, which is document order.
  awk -F'\t' '{ printf "%s", $4 } END { printf "\n" }' "$got" >"$joined"

  for triple in "$@"; do
    separated="${triple%%::*}"
    rest="${triple#*::}"
    glued="${rest%%::*}"
    barred="${rest#*::}"
    if [ -n "$barred" ] && grep -Fq "$barred" "$joined"; then
      record_failure \
        "$base joined structure text contains '$barred': the join's mark (the inline separator or the leader) is reaching the structure tree as content instead of as a layout artifact"
    elif grep -Fq "$glued" "$joined"; then
      record_failure \
        "$base joined structure text contains '$glued': the two cells are glued together with no separator"
    elif ! grep -Fq "$separated" "$joined"; then
      record_failure \
        "$base joined structure text has none of '$separated', the glued form, or the barred form; the fixture changed"
    fi
  done
}

# No layout artifact inside one structure element's content (#759).
#
# In the #274 VoiceOver pass, the statement's application line was the one
# place a ` | ' marked /Artifact<</Type /Layout>> was announced, as "vertical
# line". It was also the one place a single `text' element owned the content on
# both sides of it; on the contact line every separator falls between two
# elements and none was announced. veraPDF, the extraction matrix, and
# check_structure_text above all passed both lines alike:
# each reads marked content, and none asks which element owns the content
# around an artifact. artifact-straddle.pl asks exactly that and prints one
# line per text-bearing layout artifact whose neighbouring runs on both sides
# belong to one element.
#
# A property check with no reference value: the expected output is empty.
#
# It runs for the five profiles and for the three entrymeta groups. In those
# groups it flagged every entry heading with a join, because one `text'
# element held the whole heading line. On 2026-11-20 the maintainer listened
# to those PDFs with VoiceOver (#767): it announced "vertical line" at every
# `inline' separator, and said nothing at any `leader' fill, though both sat
# inside one element alike. So the structure this check rejects is not always
# heard; it is what made the separator heard. Each heading cell is now its own
# element under every `entrymeta' value, and the check holds for all three.
check_artifact_straddle() {
  local base="$1"
  local pdf="$work/$base.pdf"
  local got="$work/$base.straddle"

  if ! perl "$here/artifact-straddle.pl" "$pdf" >"$got" 2>"$got.err"; then
    record_failure "$base layout artifacts could not be checked against their structure elements"
    sed 's/^/    /' "$got.err"
    return
  fi
  if [ -s "$got" ]; then
    record_failure \
      "$base has a layout artifact inside one structure element's content (page, MCID before, MCID after, element, role):"
    sed 's/^/    /' "$got"
  else
    echo "  VERIFIED: every text-bearing layout artifact falls between structure elements"
  fi
}

# One extractor against its own committed baseline. Poppler, MuPDF, and PDFKit
# disagree on how to linearize the two-column entry header, so each owns a
# baseline; sharing one would only record whichever library ran last.
check_one_extractor() {
  local base="$1" label="$2" expected="$3" got="$4"

  if [ "$update" -eq 1 ]; then
    cp "$got" "$expected"
    echo "  baseline updated: $(basename "$expected")"
    return
  fi
  if [ ! -f "$expected" ]; then
    record_failure "$base missing $label baseline $(basename "$expected") (run with --update)"
    return
  fi
  runner_compare "$expected" "$got" "$got.diff"
  case "$?" in
    0) ;;
    1)
      record_failure "$base $label extraction differs from $(basename "$expected")"
      sed 's/^/    /' "$got.diff"
      ;;
    *) record_failure "$base $label baseline $(basename "$expected") is empty: nothing was compared" ;;
  esac
}

check_extraction() {
  local base="$1"

  pdftotext -enc UTF-8 "$work/$base.pdf" - | runner_normalize >"$work/$base.poppler.got"
  check_one_extractor "$base" Poppler "$here/$base.expected.txt" \
    "$work/$base.poppler.got"

  if [ "$have_mutool" -eq 1 ]; then
    mutool draw -F txt -o - "$work/$base.pdf" 2>/dev/null | normalize_mupdf \
      >"$work/$base.mupdf.got"
    check_one_extractor "$base" MuPDF "$here/$base.mupdf.txt" \
      "$work/$base.mupdf.got"
  fi

  if [ "$have_pdfkit" -eq 1 ]; then
    osascript -l JavaScript "$root/tests/extraction/pdfkit-extract.js" \
      "$work/$base.pdf" | runner_normalize >"$work/$base.pdfkit.got"
    check_one_extractor "$base" PDFKit "$here/$base.pdfkit.txt" \
      "$work/$base.pdfkit.got"
  fi
}

# An absence read out of the catalog holds only when the catalog is in plain
# text: in a compressed object stream every such grep finds nothing.
require_catalog() { # <pdf>
  grep -Eqa '/Type */Catalog' "$1" && return 0
  record_failure "$(basename "$1") has no readable catalog, so what is absent from it cannot be checked"
  return 1
}

check_untagged() {
  local base="$1"
  require_catalog "$work/$base-untagged.pdf" || return
  if grep -qa StructTreeRoot "$work/$base-untagged.pdf"; then
    record_failure "$base-untagged unexpectedly contains a structure tree"
  fi
}

# ViewerPreferences /DisplayDocTitle (#277).
#
# A viewer shows the filename in its window title, tab bar, and recent-documents
# list unless the catalog asks it not to, so the /Title careerdossier-metadata
# derives is present and unused without this flag -- PDF/UA-2 clause 8.11.2 and
# WCAG 2.1 AA 2.4.2. hyperref sets it only for a document that asks, or for
# \DocumentMetadata{...,pdfstandard=ua-2}, which meant the *-ua2.tex variants
# had it and the documented tagged path did not. The check is therefore on the
# plain fixtures, tagged and untagged, and not on the UA-2 ones: those would
# pass on hyperref's doing alone and prove nothing about ours.
check_display_doc_title() {
  local base="$1" variant

  for variant in "$base" "$base-untagged"; do
    grep -Fqa '/DisplayDocTitle true' "$work/$variant.pdf" \
      || record_failure "$variant does not request /DisplayDocTitle"
  done
}

# The other half of the contract: a document that does not want it wins.
#
# The flag is a boolean with no observable unset state, so it cannot be applied
# the way the derived fields are -- there is nothing to detect at
# \begin{document}. It is applied at hyperref load time instead, before any line
# the document itself writes, and an ordinary \hypersetup in the preamble
# overrides it. Nothing else in the suite would notice if that ordering were
# lost.
check_display_doc_title_override() {
  local base="$1"
  local pdf="$work/$base.pdf"

  require_catalog "$pdf" || return
  if grep -Fqa '/DisplayDocTitle' "$pdf"; then
    record_failure "$base kept /DisplayDocTitle despite pdfdisplaydoctitle=false"
  fi
}

# extract_word_boxes <pdf> <output>
#
# Writes one line per rendered word. Returns 1 when the extraction failed or
# found no word: two empty lists would compare equal.
extract_word_boxes() {
  pdftotext -bbox "$1" "$2.html" 2>/dev/null || return 1
  grep '<word ' "$2.html" >"$2"
}

check_visual_equivalence() {
  # Declared separately, for the reason validate_ua2 below already gives:
  # `local` expands every argument before any of its assignments take effect,
  # so the `$base` in the second and third would be the *caller's*, not the one
  # being declared here. That resolves to the right value today only because
  # tagging_profile happens to hold an identical `base`; a caller passing
  # anything else would silently build another fixture's paths, and under
  # `--jobs N` the units share one `$work`, so two of them would then race on
  # the same pair of files and a fixture could pass having compared another
  # fixture's geometry with itself.
  local base="$1"
  local tagged="$work/$base.bbox"
  local plain="$work/$base-untagged.bbox"
  # Compare every rendered word and its bounding box with an explicit 0.11pt
  # tolerance. Numeric comparison is required: rounding or truncating decimal
  # strings can turn sub-tenth-point noise across a boundary into a false
  # one-tenth-point failure.
  if ! extract_word_boxes "$work/$base.pdf" "$tagged" \
      || ! extract_word_boxes "$work/$base-untagged.pdf" "$plain"; then
    record_failure "$base word geometry could not be extracted, so it was not compared"
    return
  fi
  if ! perl - "$plain" "$tagged" >"$work/$base-layout.diff" <<'PERL'
use strict;
use warnings;

my ($plain_path, $tagged_path) = @ARGV;
open my $plain_fh, '<', $plain_path or die "open $plain_path: $!";
open my $tagged_fh, '<', $tagged_path or die "open $tagged_path: $!";
my @plain = <$plain_fh>;
my @tagged = <$tagged_fh>;

if (@plain != @tagged) {
  print "word-count mismatch: untagged=", scalar @plain,
    " tagged=", scalar @tagged, "\n";
  exit 1;
}

my $failed = 0;
for my $index (0 .. $#plain) {
  my $pattern = qr{
    <word \s+
    xMin="([0-9.]+)" \s+ yMin="([0-9.]+)" \s+
    xMax="([0-9.]+)" \s+ yMax="([0-9.]+)">
    (.*)
    </word>
  }x;
  my @plain_fields = $plain[$index] =~ $pattern;
  my @tagged_fields = $tagged[$index] =~ $pattern;
  if (@plain_fields != 5 || @tagged_fields != 5) {
    print "unparsed word at index $index\n";
    $failed = 1;
    next;
  }
  if ($plain_fields[4] ne $tagged_fields[4]) {
    print "word mismatch at index $index: '$plain_fields[4]' vs ",
      "'$tagged_fields[4]'\n";
    $failed = 1;
    next;
  }
  for my $coordinate (0 .. 3) {
    my $delta = abs($plain_fields[$coordinate] - $tagged_fields[$coordinate]);
    if ($delta > 0.11) {
      printf "geometry mismatch at word %d ('%s'), coordinate %d: " .
        "%.5f vs %.5f (delta %.5f)\n",
        $index, $plain_fields[4], $coordinate,
        $plain_fields[$coordinate], $tagged_fields[$coordinate], $delta;
      $failed = 1;
    }
  }
}
exit $failed;
PERL
  then
    record_failure "$base tagged/untagged word geometry differs"
    sed 's/^/    /' "$work/$base-layout.diff"
  fi
}

# ua2_verdict <pdf> <report>
#
# Returns 0 when veraPDF calls the PDF compliant, 1 when it calls it
# non-compliant, and 2 when it gave no verdict. The exit status and the
# report's isCompliant must agree: veraPDF documents 0 as "conforms", 1 as "at
# least one file failed", and a higher status as an error, and asks a script
# to read the report too (docs.verapdf.org/cli/validation, "Exit codes").
# `-f ua2' pins the profile, so a PDF that does not declare UA-2 fails.
ua2_verdict() {
  local rc
  verapdf -f ua2 --format xml "$1" >"$2" 2>"$2.stderr"
  rc=$?
  if [ "$rc" -eq 0 ] && grep -q '<validationReport .*isCompliant="true"' "$2" \
      && ! grep -q '<validationReport .*isCompliant="false"' "$2"; then
    return 0
  fi
  [ "$rc" -eq 1 ] && grep -q '<validationReport .*isCompliant="false"' "$2" \
    && return 1
  return 2
}

# veraPDF against the UA-2 variant. The XML report is retained as evidence; the
# console line states the verdict. `-f ua2` pins the flavour rather than letting
# veraPDF infer one from metadata, so a fixture that silently stopped declaring
# ua-2 fails here instead of being validated against something weaker.
validate_ua2() {
  # Declared separately: `local` expands every argument before any of its
  # assignments take effect, so `job="$base-ua2" report="...$job..."` would
  # dereference an unset `job` and trip `set -u`.
  local base="$1"
  local job="$base-ua2"
  local report="$reports/$job.xml"

  ua2_verdict "$work/$job.pdf" "$report"
  case "$?" in
    0) echo "  veraPDF UA-2 PASS (report: $(basename "$report"))" ;;
    1)
      record_failure "$base-ua2 failed veraPDF UA-2 validation (report: $report)"
      verapdf -f ua2 --format text -v "$work/$job.pdf" 2>/dev/null | sed 's/^/    /'
      return 1
      ;;
    *)
      record_failure "$base-ua2 got no verdict from veraPDF (see $report.stderr)"
      return 1
      ;;
  esac
}

# Tagged BibLaTeX, recorded separately and deliberately non-blocking.
#
# Tagging support inside BibLaTeX and Biber is upstream work. #77 scopes
# this fixture to recording current behavior: a failure here is reported and
# retained, but only fails the suite if CareerDossierTeX's own code caused it,
# which is a judgement the maintainer makes from the retained report.
check_biblatex_feasibility() {
  local job=biblatex-ua2

  echo "== $job (feasibility, non-blocking) =="
  if ! (cd "$work" && latexmk -lualatex -interaction=nonstopmode \
      -output-directory="$work" "$here/$job.tex" >"$work/$job.stdout" 2>&1); then
    echo "  RECORDED: $job did not build (see $work/$job.stdout)"
    echo "  Not a release blocker; review before claiming tagged BibLaTeX support."
    return
  fi

  if [ "$have_verapdf" -eq 1 ]; then
    ua2_verdict "$work/$job.pdf" "$reports/$job.xml"
    case "$?" in
      0) echo "  RECORDED: veraPDF UA-2 PASS (report: $job.xml)" ;;
      1)
        echo "  RECORDED: veraPDF UA-2 FAIL (report: $job.xml)"
        echo "  Not a release blocker unless the cause is CareerDossierTeX's own"
        echo "  code. Review the report before claiming tagged BibLaTeX support."
        ;;
      *) echo "  RECORDED: veraPDF gave no UA-2 verdict (see $job.xml.stderr)" ;;
    esac
  else
    echo "  RECORDED: built successfully; veraPDF unavailable to validate it."
  fi

  # Record the structure roles the bibliography actually produced, so the
  # documented limitations describe observed output rather than assumption.
  grep -oa '/S */[A-Za-z0-9-]*' "$work/$job.pdf" | sort | uniq -c | sort -rn \
    >"$reports/$job-structure.txt"
  echo "  RECORDED: structure roles (report: $job-structure.txt)"
}

# --------------------------------------------------------------------------
# The twelve units (#390).
#
# Each is a function that prints everything the serial runner printed for its
# group and reports its verdict through its return status alone, because a
# worker is a subshell and an assignment inside one dies with it.
#
# `local fail` shadows the global in every one of them, and that is what makes
# this tractable rather than a rewrite: `record_failure` is called from 40 sites
# across sixteen check_* helpers, and bash's dynamic scoping means its `fail=1`
# lands on the nearest `fail` up the call stack — the unit's local. Measured on
# bash 5.3 and on the macOS /bin/bash 3.2 this suite must run under. Not one of
# those 40 sites changes, so not one of them can be missed; a missed site would
# report a clean group, which is the failure this whole arrangement is against.

tagging_profile() {
  local base="$1"
  local fail=0
  echo "== $base =="
  compile_fixture "$base.tex" "$base" || return 1
  compile_fixture "$base-untagged.tex" "$base-untagged" || return 1
  check_structure "$base"
  check_two_page_furniture "$base"
  check_page_two_artifact_stream "$base"
  check_extraction "$base"
  check_structure_text "$base"
  check_artifact_straddle "$base"
  # The two-cell rows this profile actually renders. Every one of these
  # passed the extraction baselines above while glued. An entry heading's
  # cells are separate elements (#767), so its rows are checked on the joined
  # text, as "separated::glued::" with no barred form under `column'; the
  # letters' rows are one run each, as "separated|glued".
  local joins=() spec
  while IFS= read -r spec; do
    joins+=("$spec")
  done < <(assertions_get "$base" inline-join)
  [ "${#joins[@]}" -eq 0 ] \
    || check_structure_text_inline_joins "$base" "${joins[@]}"
  while IFS= read -r spec; do
    check_structure_text_separators "$base" "$spec"
  done < <(assertions_get "$base" separator)
  check_untagged "$base"
  check_display_doc_title "$base"
  check_visual_equivalence "$base"

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture "$base-ua2.tex" "$base-ua2" && validate_ua2 "$base"
  fi
  return "$fail"
}

# The labelled contact line is a one-page header fixture, so it deliberately
# sits outside the five-document loop above: that loop asserts two-page
# continuation furniture, which this fixture must not have. It still runs as
# part of the ordinary suite rather than as a separate manual step.
tagging_resume_contact_labels() {
local fail=0
echo "== resume-contact-labels =="
if compile_fixture resume-contact-labels.tex resume-contact-labels; then
  check_contact_label_tagging resume-contact-labels
  check_extraction resume-contact-labels

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture resume-contact-labels-ua2.tex resume-contact-labels-ua2 \
      && validate_ua2 resume-contact-labels
  fi
fi
return "$fail"
}

# Entry metadata set inline (#230). Outside the five-document loop for the
# same reason as the fixture above: it is a one-page document with no
# continuation furniture. The option's rendered and extracted output is pinned
# by tests/extraction; what only this suite can see is what `inline' does to the
# tagged path, which is supposed to be nothing a consumer can tell apart from
# `column' — one artifact per join, and the same logical text either way.
tagging_resume_entrymeta_inline() {
local fail=0
echo "== resume-entrymeta-inline =="
if compile_fixture resume-entrymeta-inline.tex resume-entrymeta-inline; then
  check_structure_text resume-entrymeta-inline
  check_artifact_straddle resume-entrymeta-inline
  check_structure_text_inline_joins resume-entrymeta-inline \
    'Engineer 2024–2026::Engineer2024–2026::Engineer | 2024–2026' \
    'Example Labs Toronto::Example LabsToronto::Example Labs | Toronto' \
    'Example Services Ottawa::Example ServicesOttawa::Example Services | Ottawa'
  check_extraction resume-entrymeta-inline

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture resume-entrymeta-inline-ua2.tex resume-entrymeta-inline-ua2 \
      && validate_ua2 resume-entrymeta-inline
  fi
fi
return "$fail"
}

# Entry metadata joined by a dotted leader (#678). Outside the five-document
# loop for the same reason as the fixture above. The leader is a layout
# artifact, so the structure text must be exactly the `column' and `inline'
# forms' text: the `barred' form of each triple is the leader reaching the
# structure tree, which would make assistive technology announce a row of
# periods. The fill carries no /ActualText either: the word boundary comes
# from \pdffakespace, as under `column', and nothing replaces the marks' text.
tagging_resume_entrymeta_leader() {
local fail=0
echo "== resume-entrymeta-leader =="
if compile_fixture resume-entrymeta-leader.tex resume-entrymeta-leader; then
  check_structure_text resume-entrymeta-leader
  check_artifact_straddle resume-entrymeta-leader
  check_structure_text_inline_joins resume-entrymeta-leader \
    'Engineer 2024–2026::Engineer2024–2026::Engineer .' \
    'Example Labs Toronto::Example LabsToronto::Example Labs .' \
    'Example Services Ottawa::Example ServicesOttawa::Example Services .'
  if grep -qa ActualText "$work/resume-entrymeta-leader.pdf"; then
    record_failure "resume-entrymeta-leader contains /ActualText; the leader must reach consumers as an artifact, not as replacement text"
  fi
  check_extraction resume-entrymeta-leader

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture resume-entrymeta-leader-ua2.tex resume-entrymeta-leader-ua2 \
      && validate_ua2 resume-entrymeta-leader
  fi
fi
return "$fail"
}

# Entry metadata set per section (#569). Outside the five-document loop for
# the same reason as the fixture above: one page, no continuation furniture.
# The body's Education section is `inline' and its Experience section is
# `column', so both joins meet in one structure tree, and the triples below
# cover a heading from each: the separated form is the same string for both
# layouts, which is the claim `entrymeta' rests on -- it moves ink, not
# structure -- and the glued and barred forms are the two ways a join could
# reach the tree wrongly.
tagging_resume_section_entrymeta() {
local fail=0
echo "== resume-section-entrymeta =="
if compile_fixture resume-section-entrymeta.tex resume-section-entrymeta; then
  check_structure_text resume-section-entrymeta
  check_artifact_straddle resume-section-entrymeta
  check_structure_text_inline_joins resume-section-entrymeta \
    'PhD, Physics 2012–2016::PhD, Physics2012–2016::PhD, Physics | 2012–2016' \
    'Example University Toronto::Example UniversityToronto::Example University | Toronto' \
    'Engineer 2024–2026::Engineer2024–2026::Engineer | 2024–2026' \
    'Example Labs Toronto::Example LabsToronto::Example Labs | Toronto'
  check_extraction resume-section-entrymeta

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture resume-section-entrymeta-ua2.tex resume-section-entrymeta-ua2 \
      && validate_ua2 resume-section-entrymeta
  fi
fi
return "$fail"
}

# Link decoration under `medium=screen' (#278). Outside the five-document
# loop for the same reason as the two fixtures above: one page, no continuation
# furniture. What only this suite can see is whether ulem's rebox pushed the
# underlined anchor text out of the structure tree.
tagging_resume_linkdecoration() {
local fail=0
echo "== resume-linkdecoration =="
if compile_fixture resume-linkdecoration.tex resume-linkdecoration; then
  check_structure_text resume-linkdecoration
  check_link_decoration_tagging resume-linkdecoration 'public write-up'
  check_extraction resume-linkdecoration

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture resume-linkdecoration-ua2.tex resume-linkdecoration-ua2 \
      && validate_ua2 resume-linkdecoration
  fi
fi
return "$fail"
}

# The default medium (#327). Outside the five-document loop because it asserts
# the opposite of that loop's continuation furniture: resume's body with no
# `medium' option renders as `screen', two pages with no folio and no running
# header, and no text artifact on page two. Its structure text is resume's,
# and its MuPDF and PDFKit text is resume's minus the furniture lines; its
# Poppler text also reorders each page's last entry, for the reason the
# fixture gives.
tagging_resume_default_medium() {
local fail=0
echo "== resume-default-medium =="
if compile_fixture resume-default-medium.tex resume-default-medium; then
  check_two_page_no_furniture resume-default-medium \
    'Tagged Industry Resume – Resume'
  check_page_two_artifact_stream resume-default-medium 0
  check_extraction resume-default-medium
  check_structure_text resume-default-medium
fi
return "$fail"
}

# The full recipient block (#302). Outside the loop because it is a
# one-page fixture with no continuation furniture, and because the only thing it
# is here to pin is the recipient block -- including the `\\' the user writes
# inside recipient-address, which no other fixture sets.
tagging_letter_recipient_address() {
local fail=0
echo "== letter-recipient-address =="
if compile_fixture letter-recipient-address.tex letter-recipient-address; then
  check_structure_text letter-recipient-address
  check_structure_text_separators letter-recipient-address \
    'Casey Reader Head of Engineering|Casey ReaderHead of Engineering' \
    'Head of Engineering Example Company|Head of EngineeringExample Company' \
    'Example Company 123 Discovery Avenue|Example Company123 Discovery Avenue' \
    '123 Discovery Avenue Vancouver, BC V6T 1Z4|123 Discovery AvenueVancouver, BC V6T 1Z4'

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture letter-recipient-address-ua2.tex letter-recipient-address-ua2 \
      && validate_ua2 letter-recipient-address
  fi
fi
return "$fail"
}

# The header's `note' line (#857). Outside the loop for the same reason as
# letter-recipient-address: one page, no continuation furniture. The structure
# baseline is the assertion -- the note is a text element after the contact
# items, and the name stays the stack's only heading.
tagging_resume_header_note() {
local fail=0
echo "== resume-header-note =="
if compile_fixture resume-header-note.tex resume-header-note; then
  check_structure_text resume-header-note

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture resume-header-note-ua2.tex resume-header-note-ua2 \
      && validate_ua2 resume-header-note
  fi
fi
return "$fail"
}

# The second heading level (#337). Outside the five-document loop for the
# same reason as the fixtures above: one page, no continuation furniture.
#
# Everything this fixture is here for is invisible on the rendered page. The
# heading has no rule and no size of its own, so a subsection that emitted a
# second /H2 -- or no heading element at all -- would look exactly right and
# would still flatten the hierarchy for anything reading the structure tree.
tagging_cv_subsection() {
local fail=0
echo "== cv-subsection =="
if compile_fixture cv-subsection.tex cv-subsection; then
  check_subsection_hierarchy cv-subsection
  check_structure_text cv-subsection

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture cv-subsection-ua2.tex cv-subsection-ua2 \
      && validate_ua2 cv-subsection
  fi
fi
return "$fail"
}

# Grouped publication-list numbering (#355). Outside the five-document
# loop for the same reason as the fixtures above: one page, no continuation
# furniture.
#
# The property is invisible to every geometric check in this suite. A tagged
# branch that ignored the seeded counter would print `1)' three times, which is
# a perfectly well-formed page with perfectly well-formed word geometry and the
# shipped default's own rendering; only the structure text says which numbers
# the list actually carries.
tagging_cv_publication_numbering() {
local fail=0
echo "== cv-publication-numbering =="
if compile_fixture cv-publication-numbering.tex cv-publication-numbering; then
  check_structure_text cv-publication-numbering

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture cv-publication-numbering-ua2.tex cv-publication-numbering-ua2 \
      && validate_ua2 cv-publication-numbering
  fi
fi
return "$fail"
}

# The DisplayDocTitle override sits outside the five-document loop for the same
# reason: it is a one-page fixture with no continuation furniture, and it is the
# only fixture whose preamble contradicts the package on purpose.
tagging_resume_displaydoctitle_off() {
local fail=0
echo "== resume-displaydoctitle-off =="
if compile_fixture resume-displaydoctitle-off.tex resume-displaydoctitle-off; then
  check_display_doc_title_override resume-displaydoctitle-off
fi
return "$fail"
}

# The negative control for check_heading_hierarchy and ua2_verdict: both must
# reject this fixture. The hierarchy check runs in a command substitution, so
# the failure it records stays there and is read from its output.
tagging_cv_skipped_level() {
local fail=0
local base=cv-skipped-level
local reported
echo "== $base =="
if compile_fixture "$base.tex" "$base"; then
  reported="$(check_heading_hierarchy "$base" "$work/$base.pdf")"
  require_text "$reported" 'a skipped level' \
    "$base has an /H3 and no /H2, and check_heading_hierarchy did not report it"

  if [ "$have_verapdf" -eq 1 ]; then
    ua2_verdict "$work/$base.pdf" "$reports/$base.xml"
    case "$?" in
      1) echo "  VERIFIED: an undeclared PDF is rejected as UA-2 (report: $base.xml)" ;;
      0) record_failure "$base does not declare UA-2, and ua2_verdict accepted it" ;;
      *) record_failure "$base got no verdict from veraPDF (see $reports/$base.xml.stderr)" ;;
    esac
  fi
fi
return "$fail"
}

# The statement's application line with one of its two parts (#759).
#
# The statement profile sets both the context and the application ID, so it
# only covers the line with its separator. These two groups set one part each,
# which is the other path through \__cdossier_statement_contextline:'s tagged
# branch: paragraph tagging off, one text element, `\par', paragraph tagging
# restored, and no separator. They are property checks with no committed
# baseline. The expected text is the part the fixture's own body sets, word
# for word:
#
#   * it compiles with no tagpdf diagnostic (compile_fixture), which is what
#     caught the first draft of the fix nesting P inside P;
#   * the part reaches the structure tree as one `text' run of exactly that
#     text, and the absent part reaches it nowhere;
#   * no `|' reaches the structure tree as content, and no `|' sits at a line
#     edge of the extracted page, so a missing part leaves no stray separator
#     (a separator is an artifact, which the structure text cannot see);
#   * check_artifact_straddle, check_untagged, and check_visual_equivalence,
#     as for a profile, and veraPDF UA-2 on the -ua2 variant.
#
# Arguments: the group, then which part it sets: `context' or
# `application-id'.
tagging_statement_application_part() {
  local base="$1"
  local part="$2"
  local fail=0
  local present absent got runs
  case "$part" in
    context)
      present='Application for Faculty Role'
      absent='Application ID'
      ;;
    application-id)
      present='Application ID: APP-104'
      absent='Application for Faculty Role'
      ;;
  esac
  got="$work/$base.structure.got"
  echo "== $base =="
  compile_fixture "$base.tex" "$base" || return 1
  compile_fixture "$base-untagged.tex" "$base-untagged" || return 1

  if perl "$here/structure-text.pl" "$work/$base.pdf" >"$got" 2>"$got.err"; then
    # Role and text of each run, without the page and MCID.
    runs="$(awk -F'\t' '{ print $3 "\t" $4 }' "$got")"
    require_text_line "$runs" "$(printf 'text-block\t%s' "$present")" \
      "$base has no text run of exactly '$present'"
    forbid_text "$runs" "$absent" \
      "$base carries '$absent', which its body does not set"
    forbid_text "$runs" '|' \
      "$base has a '|' in its structure text: a separator is reaching the structure tree as content"
  else
    record_failure "$base structure-element text could not be decoded"
    sed 's/^/    /' "$got.err"
  fi
  # A separator emitted for a missing part is an artifact, so the structure
  # text above cannot see it; the page can. It would sit at a line edge.
  forbid_match "$(text_extract "$work/$base.pdf")" '\|[[:space:]]*$|^[[:space:]]*\|' \
    "$base has a stray separator at a line edge"
  check_artifact_straddle "$base"
  check_untagged "$base"
  check_visual_equivalence "$base"

  if [ "$have_verapdf" -eq 1 ]; then
    compile_fixture "$base-ua2.tex" "$base-ua2" && validate_ua2 "$base"
  fi
  return "$fail"
}

# The feasibility fixture is a selectable group like any other (#367). It
# is the one group whose *only* path is behind a gate, so selecting it on a
# machine without Biber runs nothing at all -- recorded below rather than left
# to print as a pass.
tagging_biblatex_ua2() {
  local fail=0
  echo
  check_biblatex_feasibility
  return "$fail"
}

# --------------------------------------------------------------------------
# The unit list, and the two drivers.
#
# `gated_out` is decided here rather than inside the unit, and that matters: it
# is a *global* the closing report reads, and a worker's assignment to it would
# die with the subshell. The one group it can describe is the one whose only
# path is behind a gate, and when that gate is shut there is no work to dispatch
# anyway — so the fact is recorded in the parent and the unit simply is not
# added. Every other global the report reads (`skipped`, and the tool probes
# behind it) is settled before any unit runs.
unit_names=()
unit_cmds=()

# The group-to-unit map, driven from `selected` rather than written out as a
# second list of groups. That direction is the point: a name added to `groups`
# without a unit here fails the run below instead of being listed by `--list`,
# counted in the scope note, and quietly never executed — which is the same
# class of bug as a filter that selects nothing, and just as silent.
unit_for_group() {
  case "$1" in
    resume|cv|letter|academic-letter|statement)
                                printf 'tagging_profile %s' "$1" ;;
    resume-contact-labels)      printf 'tagging_resume_contact_labels' ;;
    resume-entrymeta-inline)    printf 'tagging_resume_entrymeta_inline' ;;
    resume-entrymeta-leader)    printf 'tagging_resume_entrymeta_leader' ;;
    resume-section-entrymeta)   printf 'tagging_resume_section_entrymeta' ;;
    resume-linkdecoration)      printf 'tagging_resume_linkdecoration' ;;
    resume-default-medium)      printf 'tagging_resume_default_medium' ;;
    letter-recipient-address)   printf 'tagging_letter_recipient_address' ;;
    resume-header-note)         printf 'tagging_resume_header_note' ;;
    cv-subsection)              printf 'tagging_cv_subsection' ;;
    cv-publication-numbering)   printf 'tagging_cv_publication_numbering' ;;
    resume-displaydoctitle-off) printf 'tagging_resume_displaydoctitle_off' ;;
    cv-skipped-level)           printf 'tagging_cv_skipped_level' ;;
    statement-context-only)     printf 'tagging_statement_application_part %s %s' "$1" context ;;
    statement-application-id-only)
                                printf 'tagging_statement_application_part %s %s' "$1" application-id ;;
    biblatex-ua2)               printf 'tagging_biblatex_ua2' ;;
  esac
}

for group in ${selected[@]+"${selected[@]}"}; do
  # The one group whose only path is behind a gate. Recorded here rather than
  # inside the unit because `gated_out` is a global the closing report reads,
  # and a worker's assignment to it would die with the subshell.
  if [ "$group" = biblatex-ua2 ] && [ "$have_biber" -ne 1 ]; then
    [ -n "$fixture_filter" ] \
      && gated_out+=("biblatex-ua2 (biber or latexmk missing)")
    continue
  fi
  unit_cmd="$(unit_for_group "$group")"
  if [ -z "$unit_cmd" ]; then
    echo "INTERNAL: selectable group '$group' has no unit function." >&2
    echo "  --list names it and no driver would run it, so the closing" >&2
    echo "  line would report a clean suite having skipped it entirely." >&2
    exit 2
  fi
  unit_names+=("$group")
  unit_cmds+=("$unit_cmd")
done

record_toolchain

# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
scratch="$root/build/fanout/tagging"
rm -rf "$scratch"
mkdir -p "$scratch" || { echo "cannot create $scratch" >&2; exit 2; }

# Required on both paths, before any fixture compiles (#693), and this suite is
# where it bites hardest: a nullfont run still produces a structure tree, still
# extracts, and still validates, so it would pass every gate below having
# typeset nothing. Under fan-out it matters twice over: several LuaLaTeX
# processes racing to build a cold luaotfload cache is when it goes wrong.
fanout_warm_fonts "$scratch" || exit 1
echo

if [ "$jobs" -eq 1 ]; then
  for (( i = 0; i < ${#unit_names[@]}; i++ )); do
    eval "${unit_cmds[$i]}" || fail=1
  done
else
  fanout_reset
  for (( i = 0; i < ${#unit_names[@]}; i++ )); do
    fanout_add "${unit_names[$i]}" "${unit_cmds[$i]}" || exit 2
  done

  echo "fixture-group concurrency: $jobs at a time (serial in \`make check\`)"
  echo
  fanout_run "$jobs" "$scratch"
  fanout_gather "$scratch"
  fanout_replay "$scratch"
  fanout_account "fixture groups" || fail=1
  for (( i = 0; i < ${#unit_names[@]}; i++ )); do
    case "${fanout_states[$i]}" in
      FAILED*) fail=1 ;;
    esac
  done
fi

echo
if [ "${#skipped[@]}" -gt 0 ]; then
  echo "GATES NOT RUN on this machine:"
  printf '  - %s\n' "${skipped[@]}"
  echo
fi

# A gate that is unavailable and a group that was never selected are different
# facts, and under a filter they would otherwise reach the reader as the same
# blank space (#367). This names the groups that were asked for and then
# checked nothing.
if [ "${#gated_out[@]}" -gt 0 ]; then
  echo "SELECTED BUT NOT RUN — nothing was checked for:"
  printf '  - %s\n' "${gated_out[@]}"
  echo
fi

# Every group the filter selected was gated out, so not one assertion was made.
# "All passed" would be true and useless -- it is the same sentence a run that
# checked twelve groups prints. This is the pattern-matched-nothing failure in
# another costume, so it fails the same way. Unreachable without a filter, so
# `make check` and the CI job are unaffected.
if [ "${#gated_out[@]}" -gt 0 ] && [ "${#gated_out[@]}" -eq "${#selected[@]}" ]; then
  echo "NO TAGGING FIXTURE RAN$scope_note"
  echo "  Every selected group needs a tool this machine does not have."
  echo "Reports: $reports"
  exit 1
fi

if [ "$fail" -eq 0 ]; then
  if [ "$update" -eq 1 ]; then
    echo "BASELINES UPDATED — review the diff before committing.$scope_note"
  else
    echo "ALL TAGGING FIXTURES PASSED$scope_note"
  fi
else
  echo "TAGGING FIXTURES FAILED$scope_note"
fi
echo "Reports: $reports"
exit "$fail"
