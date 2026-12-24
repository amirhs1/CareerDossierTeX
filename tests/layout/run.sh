#!/usr/bin/env bash
# run.sh — CareerDossierTeX layout-stress runner
#
# Compiles each layout fixture with LuaLaTeX and asserts the page-level
# properties that a document class must keep under stress:
#
#   - it compiles with exit 0;
#   - it produces no overfull boxes (long URLs break; long headings wrap);
#   - under `medium=print' a one-page document prints no page furniture, and a
#     longer one prints a folio on every page and a running header after page
#     one; under `medium=screen' no page carries either;
#   - a `two-page' fixture actually spans at least two pages;
#   - a `pages <n>' fixture has exactly <n> pages (#859);
#   - no `two-page' fixture splits a hyphenated word across a page break, and
#     no `prose-breaks' one, a letter or a statement, strands a single line of
#     a paragraph at a page boundary (#171, via page-break-check.awk);
#   - no `keep-together' fixture strands a heading from its material, or splits
#     a list leaving a single typeset line of it on a page (#145, #564,
#     the latter via list-remnant.awk);
#   - no page a policy governs falls below `$page_fill_min` of its goal, read
#     from `\tracingpages` output via page-fill.awk (#334). Everything
#     above asserts only that material stays *together*, and all of it passes on
#     a half-empty page. `make review-pagefill` is the same measurement as a
#     full report.
#
# A fixture carrying
#
#   % PAGEFILLFLOOR: <pct>
#
# declares an accepted fill below the global floor, and the runner fails when
# that declaration is no longer needed. See the page-fill block below.
#
# A fixture carrying
#
#   % STRETCHCONTROL: <pt> pt
#
# additionally declares that its clean setting is bought by
# \CDossierEmergencyStretch, and states the deficit it sets with that token
# zeroed. The runner rebuilds it with the token at 0pt and requires the
# overfull box to appear: for such a fixture, "no overfull boxes" above is the
# assertion, and this is the proof that the assertion is still testing the
# token rather than passing for some unrelated reason (#310).
#
# A fixture carrying
#
#   % LABELEDGE: <n>
#
# declares <n> list labels, and the runner requires every one to start at or
# inside the text edge, read from word geometry via label-edge.awk (#688). The
# labels are words of the shape `N)' unless the fixture also carries
#
#   % LABELPATTERN: <extended regular expression>
#
# naming its own, as a CDossierItemize fixture does (#750).
#
# A fixture carrying
#
#   % STRANDCONTROL: <title>
#
# declares that its heading <title> ends a page once the heading bounds are 0,
# and the runner rebuilds it that way and requires the stranded-heading check to
# name it (#744). See the stranded-heading block below.
#
# Final visual correctness (spacing, balance, typographic detail) remains a
# human review of the rendered PDF; this runner guards the properties a machine
# can check reliably without freezing an unsettled design.
#
# Requirements: lualatex, and pdftotext and pdfinfo (poppler). A fixture fails
# when either is missing.
# Run from anywhere; the repository root is placed on TEXINPUTS.
#
# Usage:
#   ./run.sh                    every fixture — the full suite (CI adds --jobs N)
#   ./run.sh <pattern>          only the fixtures matching <pattern>
#   ./run.sh --list [<pattern>] print the selection and compile nothing
#
# or, through the Makefile:  make layout FIXTURE=<pattern>
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
# Every output, the PDFs and logs and the .stdout capture, goes to
# build/layout/, never beside the fixtures (#586). The working directory stays
# here, so \input{$tex} and the .inc bodies' relative \input still resolve
# against this directory.
out="$root/build/layout"
mkdir -p "$out" || exit 1
cd "$here" || exit 1

# Extracted-text guards that answer "could not check" apart from "absent"
# (#398). Sourced unconditionally: every furniture, contact, and
# keep-together assertion below goes through it, fanned out or not.
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/control.sh
. "$root/tests/lib/control.sh"

# Which fixture gets which assertion: assertions.txt, read once here (#781).
# A table that names a fixture no longer on disk stops the run before any
# build, so a renamed fixture cannot quietly lose its assertions.
# shellcheck source=tests/lib/assertions.sh
. "$root/tests/lib/assertions.sh"
assertions_load "$here/assertions.txt" "$here" a4-paper running-label \
  page-one-label-once contact-wrap blank-fields keep-together orphan-probe \
  two-page prose-breaks pages || exit 2

# Fixture selection (#359).
#
# With no pattern every fixture runs and nothing about this suite has changed;
# that is the invocation CI makes and the one `make check` makes. A pattern
# selects a subset, so a development loop can re-run the one fixture that failed
# instead of paying for every compile ahead of it.
#
# The pattern is a shell glob matched anywhere in the basename, so `two-page`
# behaves as a substring search while `resume-*` anchors at the start. It is
# left unquoted in the `case` below for exactly that reason.
#
# A pattern that selects nothing exits nonzero rather than reporting a clean
# run. Every assertion this suite makes is made per fixture, so a run with no
# fixtures passes all of them, and "0 fixtures, all passed" is indistinguishable
# from a suite that actually checked something.
#
# Fixture-level concurrency (#390) is opt-in through `--jobs N`, which
# `make layout JOBS=N` passes through. With no `--jobs`, or `--jobs 1`, this
# runner takes the serial path below and is the suite it has always been: the
# same fixtures, in the same order, with byte-identical output.
fixture_filter=""
list_only=0
list_units_only=0
jobs=1
while [ "$#" -gt 0 ]; do
  case "$1" in
    --list)   list_only=1; shift ;;
    # The units the drivers would dispatch. Here that is exactly `--list`, since
    # every unit is one fixture; tests/lint/run-fixture-filter.sh asserts it.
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

if [ "$list_only" -eq 1 ] || [ "$list_units_only" -eq 1 ]; then
  # Identical lists on purpose: every unit this runner dispatches is one
  # fixture, so `--list-units` differing from `--list` would itself be the bug
  # the lint's dispatch check exists to catch.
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

# $here joins TEXINPUTS so a zero-stretch control wrapper resolves the fixture
# it \inputs by search path and not only by the working directory it inherits.
export TEXINPUTS="$here:$root:${TEXINPUTS:-}"
control_dir="$(mktemp -d "${TMPDIR:-/tmp}/careerdossier-layout-control.XXXXXX")"
trap 'rm -rf "$control_dir"' EXIT
fail=0

# Minimum page fill, as a percentage of `\pagegoal`, for every page the check
# governs — see the page-fill block below for which pages those are.
#
# 90 is a ratchet, not a fill policy. It asks whether a page got worse than
# anything the project has deliberately accepted, not how full a page should
# be: every governed page fills more, except in the fixtures that declare a
# floor of their own.
#
# A fixture whose own accepted state sits below this declares its own floor; see
# `% PAGEFILLFLOOR:` below. Setting `CDOSSIER_PAGE_FILL_MIN=` empty measures and
# reports without asserting, which is how a candidate value is explored.
page_fill_min="${CDOSSIER_PAGE_FILL_MIN-90}"

# The medium a fixture renders under (#327), read from the class options it
# passes rather than inferred from its file name. A name could only ever say
# `screen' or nothing, so once nothing meant the default and the default moved,
# every fixture that passes no option would have been checked against the
# wrong medium.
#
# A fixture states its options in \documentclass[...] or, as a wrapper does, in
# \PassOptionsToClass{...} before the \input{*.tex} of the fixture it wraps, so
# the search follows that chain to the file holding \documentclass. With no
# `medium' anywhere on it the class default applies, `screen', as README.md and
# the manual document it. That value is written here, not read from
# careerdossier-base.sty: a harness that took the default from the code under
# test would agree with it whatever it said.
#
# Prints `print' or `screen'. Returns 1, printing nothing, for a chain that
# names both, names any other value, or ends before a \documentclass: the
# caller reports that rather than guessing.
layout_fixture_medium() { # <fixture.tex>
  local file="$1" found="" value values hops=0
  while :; do
    [ -f "$file" ] || return 1
    hops=$(( hops + 1 ))
    [ "$hops" -le 8 ] || return 1
    values="$(
      sed -n -E 's/^[[:space:]]*\\(documentclass\[|PassOptionsToClass\{)([^]}]*).*/\2/p' "$file" \
        | tr ',' '\n' \
        | sed -n -E 's/^[[:space:]]*medium[[:space:]]*=[[:space:]]*([^[:space:]]*)[[:space:]]*$/\1/p'
    )"
    while IFS= read -r value; do
      [ -n "$value" ] || continue
      case "$found" in
        ''|"$value") found="$value" ;;
        *) return 1 ;;
      esac
    done <<EOF
$values
EOF
    grep -q '^[[:space:]]*\\documentclass' "$file" && break
    file="$(sed -n -E 's/^[[:space:]]*\\input\{([^}]*\.tex)\}.*/\1/p' "$file" | head -n 1)"
    [ -n "$file" ] || return 1
  done
  case "${found:-screen}" in
    print|screen) printf '%s\n' "${found:-screen}" ;;
    *) return 1 ;;
  esac
}

# The section and subsection titles a fixture typesets, one per line, for the
# stranded-heading check below (#333, #337, #744).
#
# One pattern reads both spellings, \CDossierSection and \CDossierSubsection,
# so the two cannot drift apart. Until #744 they had: the pattern spelt the
# optional `Sub' before a lower-case `section', which \CDossierSubsection
# matched and \CDossierSection never could, so no section heading was checked.
#
# The fixture's own source is not the whole of what it typesets. A fixture may
# \input an `.inc' body it shares with its siblings, or, as every *-a4-* and
# *-screen-* wrapper does, the `.tex' fixture it wraps, and a heading in that
# file is on its pages too. So every \input is followed, up to eight levels
# below the fixture, and its titles are collected with the fixture's.
# A name without an extension resolves as TeX would, trying `.tex' after it.
layout_heading_titles() { # <file> [depth]
  local file="$1" depth="${2:-0}" child children
  [ "$depth" -le 8 ] || return 0
  [ -f "$file" ] || file="$file.tex"
  [ -f "$file" ] || return 0
  sed -n -E 's/.*\\(CDossier(Subs|S)ection|(sub)?section\*?)\{([^}]*)\}.*/\4/p' "$file"
  children="$(sed -n -E 's/^[^%]*\\input\{([^}]*)\}.*/\1/p' "$file")"
  while IFS= read -r child; do
    [ -n "$child" ] || continue
    layout_heading_titles "$child" $(( depth + 1 ))
  done <<EOF
$children
EOF
}

# Prints each heading in <titles> that is the last line of text on a page of
# <pdf> other than its last, as `<page>\t<title>', and nothing when none is.
# Returns 2 when a page's text could not be extracted.
# The folio is not text for this purpose: `Page N of M' is furniture, and a
# heading directly above it is still the last thing the page says.
layout_stranded_headings() { # <pdf> <pages> <titles>
  local pdf="$1" pages="$2" titles="$3" n page_text last_line sec
  for (( n = 1; n < pages; n++ )); do
    page_text="$(text_page "$pdf" "$n")"
    text_is_unavailable "$page_text" && return 2
    last_line="$(printf '%s\n' "$page_text" | grep -v '^[[:space:]]*$' \
                 | grep -Ev 'Page [0-9]+ of [0-9]+' | tail -1)"
    while IFS= read -r sec; do
      [ -n "$sec" ] || continue
      [ "$last_line" = "$sec" ] && printf '%s\t%s\n' "$n" "$sec"
    done <<EOF
$titles
EOF
  done
  return 0
}

# Blank letter fields (#689), for letter-blank-fields only.
#
# The fixture is a filled letter. This builds it a second time with `date`,
# `salutation`, and `closing` blanked, through a wrapper like the controls in
# layout_fixture, and compares the two builds. Every claim sets a distance in
# the blank build against the matching distance in the filled one, so nothing
# here is a reference value: the filled build is the reference #689 decided on.
# The fixture's header comment states each claim.
#
# Positions are `pdftotext -bbox` word boxes, in bp. Every marker is set in the
# body font at the body size, so the difference of two yMin values is the
# difference of two baselines. Two distances count as equal within
# $letter_blank_tol bp: equal TeX glue sums give equal PDF positions, and the
# smallest defect #689 measured is 3.61 bp.
letter_blank_tol=0.01

# letter_marker <bbox> <word> <first|last> <yMin|yMax>
#
# Prints the attribute of the first or last word box whose text is <word>.
# Returns 1, printing nothing, when no box carries that text, and 2 when the
# extraction could not be performed (#398).
letter_marker() {
  text_is_unavailable "$1" && return 2
  awk -v word="$2" -v which="$3" -v attr="$4" '
    index($0, ">" word "</word>") && match($0, attr "=\"[-0-9.]+\"") {
      value = substr($0, RSTART + length(attr) + 2, RLENGTH - length(attr) - 3)
      found = 1
      if (which == "first") { print value; exit }
    }
    END { if (!found) exit 1; if (which == "last") print value }
  ' <<< "$1"
}

letter_minus() { # <a> <b>: prints a - b
  awk -v a="$1" -v b="$2" 'BEGIN { printf "%.3f\n", a - b }'
}

letter_near() { # <a> <b>: 0 when a and b agree within $letter_blank_tol
  awk -v a="$1" -v b="$2" -v t="$letter_blank_tol" \
    'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d <= t) }'
}

letter_blank_fields() { # <fixture.tex> <base>
  local tex="$1" base="$2" blank pass bbox_f bbox_b sig_gap
  blank="$control_dir/$base-blank"
  {
    printf '\\AddToHook{begindocument/before}'
    printf '{\\CDossierLetterSetup{date={},salutation={},closing={}}}\n'
    printf '\\input{%s}\n' "$tex"
  } > "$blank.tex"
  # Two passes, as the fixture itself gets, so the two builds differ in the
  # three values and in nothing else.
  runner_lualatex 2 "$blank.stdout" -output-directory="$control_dir" "$blank.tex"
  pass=$?
  if [ "$pass" -ne 0 ]; then
    echo "  BLANK-FIELD BUILD FAILED TO COMPILE on pass $pass (see $blank.log)"
    return 1
  fi

  bbox_f="$(pdftotext -bbox "$out/$base.pdf" - 2>/dev/null)" \
    || bbox_f="$CDTEXT_UNAVAILABLE"
  bbox_b="$(pdftotext -bbox "$blank.pdf" - 2>/dev/null)" \
    || bbox_b="$CDTEXT_UNAVAILABLE"
  sig_gap="$(sed -n 's/^CDOSSIERTEST signature-gap-bp=//p' "$blank.log" | head -1)"
  letter_blank_judge "$bbox_f" "$bbox_b" "$sig_gap"
}

# The verdict on the two builds' word boxes and the signature gap in bp.
letter_blank_judge() { # <filled boxes> <blank boxes> <signature gap>
  local bbox_f="$1" bbox_b="$2" sig_gap="$3"
  local var build word which attr value state fail=0
  local hdr_f date_f rcpt_f sal_f end_f close_f
  local hdr_b rcpt_b start_b end_b end_bottom_b name_b
  local want got

  # Every position is read before any claim is judged. A claim made about a
  # position that was never read would be a verdict about a page nobody
  # measured (#398), so a missing marker fails the check on its own terms.
  while read -r var build word which attr; do
    if [ "$build" = filled ]; then
      value="$(letter_marker "$bbox_f" "$word" "$which" "$attr")"
    else
      value="$(letter_marker "$bbox_b" "$word" "$which" "$attr")"
    fi
    state=$?
    if [ "$state" -eq 1 ] || { [ "$state" -eq 0 ] && [ -z "$value" ]; }; then
      echo "  BLANK-FIELD MARKER NOT FOUND: '$word' in the $build build"; fail=1
    elif [ "$state" -ne 0 ]; then
      echo "  UNCHECKABLE BLANK FIELDS: the $build build yielded no word boxes"
      fail=1
    fi
    printf -v "$var" '%s' "$value"
  done <<'EOF'
hdr_f        filled headerline@example.com first yMin
date_f       filled DATELINE               first yMin
rcpt_f       filled RECIPIENTLINE          first yMin
sal_f        filled SALUTATIONLINE         first yMin
end_f        filled BODYEND                first yMin
close_f      filled CLOSINGLINE            first yMin
hdr_b        blank  headerline@example.com first yMin
rcpt_b       blank  RECIPIENTLINE          first yMin
start_b      blank  BODYSTART              first yMin
end_b        blank  BODYEND                first yMin
end_bottom_b blank  BODYEND                first yMax
name_b       blank  SIGNATURELINE          last  yMin
EOF
  case "$sig_gap" in
    ''|*[!0-9.]*)
      echo "  UNCHECKABLE BLANK CLOSING: the blank build's log records no signature gap"
      fail=1
      ;;
  esac
  [ "$fail" -eq 0 ] || return 1

  # A blank date: the recipient line takes the date line's place.
  want="$(letter_minus "$date_f" "$hdr_f")"
  got="$(letter_minus "$rcpt_b" "$hdr_b")"
  if letter_near "$got" "$want"; then
    echo "  blank date: recipient line ${got} bp below the header, as a date's"
  else
    echo "  BLANK DATE MOVES THE RECIPIENT: ${got} bp below the header, where a"
    echo "    filled date's line sits ${want} bp below it"
    fail=1
  fi

  # A blank salutation: the body takes the salutation's place.
  want="$(letter_minus "$sal_f" "$rcpt_f")"
  got="$(letter_minus "$start_b" "$rcpt_b")"
  if letter_near "$got" "$want"; then
    echo "  blank salutation: body ${got} bp below the recipient, as a salutation's"
  else
    echo "  BLANK SALUTATION MOVES THE BODY: ${got} bp below the recipient line,"
    echo "    where a filled salutation's line sits ${want} bp below it"
    fail=1
  fi

  # A blank closing: the name is still typeset, below the body.
  if awk -v n="$name_b" -v e="$end_b" 'BEGIN { exit !(n > e) }'; then
    echo "  blank closing: the name is still typeset below the body"
  else
    echo "  BLANK CLOSING DROPS THE NAME: no SIGNATURELINE below the body"
    return 1
  fi

  # No closing line: the name sits one signature gap below the place of the
  # filled closing line, so neither that line nor its paragraph space is left.
  want="$(awk -v c="$close_f" -v e="$end_f" -v g="$sig_gap" \
            'BEGIN { printf "%.3f\n", c - e + g }')"
  got="$(letter_minus "$name_b" "$end_b")"
  if letter_near "$got" "$want"; then
    echo "  blank closing: no closing line; the name sits ${sig_gap} bp below its place"
  else
    echo "  BLANK CLOSING LEAVES SPACE: the name sits ${got} bp below the body's"
    echo "    last line, where the filled closing line's place plus the"
    echo "    ${sig_gap} bp signature gap is ${want} bp"
    fail=1
  fi

  # The gap from the body's last line to the name, between em-boxes.
  got="$(letter_minus "$name_b" "$end_bottom_b")"
  if awk -v a="$got" -v g="$sig_gap" -v t="$letter_blank_tol" \
       'BEGIN { exit !(a + t >= g) }'; then
    echo "  blank closing: ${got} bp from the body to the name, at least ${sig_gap} bp"
  else
    echo "  BLANK CLOSING NARROWS THE SIGNATURE GAP: ${got} bp from the body's"
    echo "    last line to the name, below the ${sig_gap} bp signature gap"
    fail=1
  fi
  return "$fail"
}

# The checks below take the text or the word boxes of a PDF, print what they
# find, and return 1 on a failure. layout_controls hands each one an input built
# to break it.

# Page one carries the running label <count> times. 0 is the usual count, so a
# page whose text could not be read is a failure of its own.
layout_page_one_label() { # <page text> <label> <count> <base>
  local label_count
  if ! label_count="$(text_count_lines "$1" "$2")"; then
    echo "  UNCHECKABLE PAGE-ONE RUNNING LABEL count: no page text, or no"
    echo "    furniture label for $4; nothing was asserted."
    return 1
  elif [ "$label_count" -ne "$3" ]; then
    echo "  UNEXPECTED PAGE-ONE RUNNING LABEL count: $label_count"
    return 1
  fi
}

# The contact items of resume-contact-wrap.inc, one per line.
contact_items='alexandria.montgomery.fitzgerald@a-very-long-department.example.org
+1 416 555 0142
Greater Toronto Regional Office, Ontario, Canada
example.org/alexandria-montgomery-fitzgerald/portfolio
linkedin.com/in/alexandria-montgomery-fitzgerald
github.com/alexandria-montgomery-fitzgerald
scholar.google.com/citations?user=AlexandriaMontgomery
ORCID: 0000-0002-1825-0097'

layout_contact_wrap() { # <text> <base>
  local fail=0 item item_fail=0 state
  text_matches "$1" '^[[:space:]]*\||\|[[:space:]]*$'; state=$?
  if [ "$state" -eq 0 ]; then
    echo "  ORPHAN CONTACT SEPARATOR"; fail=1
  elif [ "$state" -ne 1 ]; then
    echo "  UNCHECKABLE CONTACT SEPARATORS: no -layout text for $2"; fail=1
  else
    echo "  wrapped contact lines have no orphan separators"
  fi
  while IFS= read -r item; do
    text_contains "$1" "$item"; state=$?
    if [ "$state" -eq 1 ]; then
      echo "  SPLIT CONTACT ITEM: $item"; item_fail=1
    elif [ "$state" -ne 0 ]; then
      echo "  UNCHECKABLE CONTACT ITEM: $item"; item_fail=1
    fi
  done <<< "$contact_items"
  if [ "$item_fail" -eq 0 ]; then
    echo "  every contact item remains on one visual line"
  else
    fail=1
  fi
  return "$fail"
}

layout_label_edges() { # <word boxes> <declared labels> <label pattern, or empty>
  local records seen edge intruding
  records="$(awk -v pattern="$3" -f "$here/label-edge.awk" <<< "$1")"
  seen="$(awk -F'\t' '$1 == "SUMMARY" { print $2 }' <<< "$records")"
  edge="$(awk -F'\t' '$1 == "SUMMARY" { print $3 }' <<< "$records")"
  intruding="$(awk -F'\t' '$1 == "INTRUDES" {
    printf "    %s starts at %s, left of the text edge at %s\n", $2, $3, $4 }' <<< "$records")"
  if [ "${seen:-0}" != "$2" ]; then
    echo "  LABEL COUNT MISMATCH: the fixture declares $2 labels,"
    echo "    the PDF carries ${seen:-none}, so the edge check proves nothing"
    return 1
  elif [ -n "$intruding" ]; then
    echo "  LABELS IN THE MARGIN:"
    printf '%s\n' "$intruding"
    return 1
  fi
  echo "  all $seen labels start at or inside the text edge ($edge)"
}

layout_page_breaks() { # <word boxes> <running label> <prose: 1 or 0> <base>
  local findings state kind pg text
  findings="$(awk -v furniture="$2" -v prose="$3" \
                -f "$here/page-break-check.awk" <<< "$1")"
  state=$?
  if [ "$state" -ne 0 ] || text_is_unavailable "$1"; then
    echo "  UNCHECKABLE PAGE BREAKS: no word geometry was read for $4"
    return 1
  fi
  [ -n "$findings" ] || return 0
  while IFS="$(printf '\t')" read -r kind pg text; do
    [ -n "$kind" ] || continue
    case "$kind" in
      BROKEN)
        echo "  HYPHENATED WORD SPLIT ACROSS PAGE BREAK: page $pg ends '$text'"
        ;;
      *)
        echo "  $kind LINE: page $pg: '$text'"
        ;;
    esac
  done <<< "$findings"
  return 1
}

# control_letter <y of each marker, or - to leave it out>...: the word boxes of
# a one-page letter for letter_blank_judge.
control_letter() {
  local word
  echo '<page width="612" height="792">'
  for word in headerline@example.com DATELINE RECIPIENTLINE SALUTATIONLINE \
      BODYSTART BODYEND CLOSINGLINE SIGNATURELINE; do
    [ "$1" = - ] || control_word 72 "$1" "$word"
    shift
  done
}

layout_controls() {
  local page='<page width="612" height="792">' folio filled nl='
'
  echo "== controls =="

  # The folio stands below the last body line, where it must not hide the
  # hyphen.
  folio="$(control_word 280 740 'Page 1 of 2')$nl</page>$nl$page"
  folio="$folio$nl$(control_word 72 72 'cated')$nl</page>"
  control "a page that ends with a whole word" OK \
    layout_page_breaks "$page$nl$(control_word 72 700 'dedicated')$nl$folio" '' 0 control
  control "a page that ends with a hyphen" "HYPHENATED WORD SPLIT" \
    layout_page_breaks "$page$nl$(control_word 72 700 'dedi-')$nl$folio" '' 0 control

  control "whole contact items" OK layout_contact_wrap "$contact_items" control
  control "a contact line that ends with a separator" "ORPHAN CONTACT SEPARATOR" \
    layout_contact_wrap "$contact_items |" control
  control "a contact line that starts with a separator" "ORPHAN CONTACT SEPARATOR" \
    layout_contact_wrap "| $contact_items" control
  control "a contact item on two lines" "SPLIT CONTACT ITEM: +1 416 555 0142" \
    layout_contact_wrap "${contact_items/416 555/416${nl}555}" control

  control "a label at the text edge" OK layout_label_edges \
    "$(control_word 72 100 '1)'; control_word 72 80 Publications)" 1 ''
  control "a label left of the text edge" "LABELS IN THE MARGIN" layout_label_edges \
    "$(control_word 66 100 '1)'; control_word 72 80 Publications)" 1 ''
  control "fewer labels than declared" "LABEL COUNT MISMATCH" layout_label_edges \
    "$(control_word 72 100 '1)'; control_word 72 80 Publications)" 2 ''

  control "no running label on page one" OK \
    layout_page_one_label "Ada Lovelace" "Cover Letter" 0 control
  control "a running label on page one" "PAGE-ONE RUNNING LABEL count: 1" \
    layout_page_one_label "Cover Letter${nl}Ada Lovelace" "Cover Letter" 0 control
  control "a display title repeated as a running label" \
    "PAGE-ONE RUNNING LABEL count: 2" \
    layout_page_one_label "Cover Letter${nl}Cover Letter" "Cover Letter" 1 control

  # One line is 30bp below the last and the signature gap is 36bp. In the blank
  # letter each line takes the place of the one left out above it.
  filled="$(control_letter 100 130 160 190 220 400 430 466)"
  control "a letter that closes up over blank fields" OK \
    letter_blank_judge "$filled" "$(control_letter 100 - 130 - 160 340 - 406)" 36
  control "a blank date that leaves its line" "BLANK DATE MOVES THE RECIPIENT" \
    letter_blank_judge "$filled" "$(control_letter 100 - 160 - 190 370 - 436)" 36
  control "a blank salutation that leaves its line" "BLANK SALUTATION MOVES THE BODY" \
    letter_blank_judge "$filled" "$(control_letter 100 - 130 - 190 370 - 436)" 36
  control "a blank closing that drops the name" "BLANK CLOSING DROPS THE NAME" \
    letter_blank_judge "$filled" "$(control_letter 100 - 130 - 160 340 - 90)" 36
  control "a blank closing that leaves its line" "BLANK CLOSING LEAVES SPACE" \
    letter_blank_judge "$filled" "$(control_letter 100 - 130 - 160 340 - 436)" 36
  control "a blank closing that narrows the signature gap" \
    "BLANK CLOSING NARROWS THE SIGNATURE GAP" \
    letter_blank_judge "$filled" "$(control_letter 100 - 130 - 160 340 - 376)" 36
  echo
}

# One fixture, start to finish (#390).
#
# `local fail` shadows the global deliberately: every assertion sets it, and
# the return below is the only channel out of a worker subshell.
layout_fixture() {
  local tex="$1"
  local fail=0
  local base="${tex%.tex}"
  # Guard state, kept local for the same reason `fail` is: a fan-out worker is
  # a subshell, but the serial path runs every fixture in one shell and a stale
  # value carried between them would be read as a verdict.
  local state=0 paper_re paper_label paper_wrong paper_info keep_unchecked=0 medium=""
  echo "== $tex =="

  # `\tracingpages=1` goes on the command line rather than into a rebuild of
  # its own. It changes nothing but the log — the PDF is byte-identical — and
  # this way the page-fill measurement below reads the same run the rest of the
  # assertions are made against, instead of a second compile that has to be
  # argued to be equivalent. `-jobname` keeps the artifact names the fixture
  # would have produced on its own. The space after `1` terminates the number
  # scan before `\input`, which is an expandable macro in LaTeX and would
  # otherwise be expanded while TeX looked for another digit.
  runner_lualatex 2 "$out/$base.stdout" -jobname="$base" \
    -output-directory="$out" "\\tracingpages=1 \\input{$tex}"
  case "$?" in
    0) ;;
    1) echo "  COMPILE FAILED (see $out/$base.log)"; return 1 ;;
    *) echo "  RERUN FAILED (see $out/$base.log)"; return 1 ;;
  esac

  # No overfull boxes.
  overfull="$(runner_log_overfull "$out/$base.log")"
  case "$?" in
    1) echo "  no overfull boxes" ;;
    0)
      echo "  OVERFULL BOXES: $(printf '%s\n' "$overfull" | wc -l | tr -d ' ')"
      printf '%s\n' "$overfull" | sed 's/^/    /' | head -5; fail=1
      ;;
    *) echo "  UNREADABLE LOG: $out/$base.log was not scanned for overfull boxes"; fail=1 ;;
  esac

  # Negative control for the two fixtures that exist to keep
  # \CDossierEmergencyStretch honest (#272, #310). Rebuilt with the
  # token zeroed, each must go overfull; a fixture whose text drifted far
  # enough to set clean either way would otherwise keep passing the check
  # above while asserting nothing. The declared deficit is reported next to
  # the measured one rather than compared, because the exact figure moves with
  # the font version and the engine, while its presence does not.
  declared="$(sed -n 's/^% STRETCHCONTROL:[[:space:]]*//p' "$tex" | head -1)"
  if [ -n "$declared" ]; then
    # The control wrapper is built outside this directory: the fixture list was
    # globbed out of *.tex before the loop started, so a wrapper written here
    # would escape this run and then be compiled as a fixture by the next one.
    # \AddToHook, unlike \AtBeginDocument, is a format-level command and may
    # precede \documentclass, which is what lets the wrapper reach into a
    # fixture that carries its own class line.
    control="$control_dir/$base-zero-stretch"
    {
      printf '\\AddToHook{begindocument/before}'
      printf '{\\setlength{\\emergencystretch}{0pt}}\n'
      printf '\\input{%s}\n' "$tex"
    } > "$control.tex"
    if ! runner_lualatex 1 "$control.stdout" \
         -output-directory="$control_dir" "$control.tex"; then
      echo "  ZERO-STRETCH CONTROL FAILED TO COMPILE (see $control.log)"; fail=1
    else
      measured="$(grep -oE 'Overfull \\hbox \([0-9.]+pt' "$control.log" \
                  | sed 's/.*(//' | head -1)"
      if [ -n "$measured" ]; then
        echo "  negative control fired: ${measured} over with the token zeroed"
        echo "    (fixture declares $declared)"
      else
        echo "  NEGATIVE CONTROL DID NOT FIRE: with \\CDossierEmergencyStretch"
        echo "    zeroed this fixture still sets clean, so its \"no overfull"
        echo "    boxes\" result is no longer evidence that the token reaches"
        echo "    the page. Restore the stress rather than dropping the check."
        echo "    Check $control.log for font-loading errors first: a run that"
        echo "    typeset nothing reports no overfull box either, and that"
        echo "    looks identical to a fixture whose text drifted."
        fail=1
      fi
    fi
  fi

  # Page count from the "Output written ... (N page[s])" line.
  pages="$(grep -oE 'Output written on .*\(([0-9]+) page' "$out/$base.log" \
           | grep -oE '\(([0-9]+) page' | grep -oE '[0-9]+' | tail -1)"
  pages="${pages:-0}"
  echo "  pages: $pages"

  # A fixture whose claim is its page count states it (#859). The page-fill
  # floor below also fails a page that a section need-check ended early, but
  # only when the hole it leaves exceeds the floor's margin; the extra page that
  # break starts is the defect, and this states it directly.
  if expected_pages="$(assertions_get "$base" pages)"; then
    if [ "$pages" != "$expected_pages" ]; then
      echo "  EXPECTED exactly $expected_pages page(s), got $pages"; fail=1
    else
      echo "  page count as declared: $pages"
    fi
  fi

  # Every a4-paper fixture must produce an actual ISO A4 media box. This catches
  # a class accepting the public option but silently retaining Letter paper.
  #
  # pdfinfo's output is captured before it is matched (#398). Piped
  # straight into `grep -Eq`, grep's early exit hands pdfinfo a SIGPIPE and
  # `pipefail` turns a match into a non-zero pipeline — reported here as the
  # wrong paper size, about a document with the right one.
  if assertions_has "$base" a4-paper; then
    paper_re='^Page( +[0-9]+)? size:.*\(A4\)$'
    paper_label='A4'; paper_wrong='WRONG PAPER SIZE: expected A4'
  else
    paper_re='^Page( +[0-9]+)? size:.*\(letter\)$'
    paper_label='default Letter'
    paper_wrong='WRONG DEFAULT PAPER SIZE: expected Letter'
  fi
  if ! command -v pdfinfo >/dev/null 2>&1; then
    echo "  pdfinfo absent: cannot verify $paper_label media box"; fail=1
  else
    paper_info="$(pdfinfo -f 1 -l 1 "$out/$base.pdf" 2>/dev/null)" \
      || paper_info="$CDTEXT_UNAVAILABLE"
    text_matches "$paper_info" "$paper_re"
    case "$?" in
      0) echo "  $paper_label media box confirmed" ;;
      1)
        echo "  $paper_wrong"
        printf '%s\n' "$paper_info" | grep -E '^Page( +[0-9]+)? size:' | sed 's/^/    /'
        fail=1
        ;;
      *)
        echo "  UNCHECKABLE MEDIA BOX: pdfinfo produced nothing readable for"
        echo "    $out/$base.pdf, so the $paper_label assertion was never made."
        fail=1
        ;;
    esac
  fi

  # Under `medium=print`, shared page furniture is suppressed entirely for a
  # one-page document, and a multi-page document carries `Page N of M`
  # throughout and an identity-derived running header from page two onwards.
  # Under `medium=screen` (#184), the default since #327, neither is emitted on
  # any page. The medium is the one the fixture's class options name, read by
  # layout_fixture_medium above. Check extracted text rather than exact
  # coordinates so the test guards behavior without freezing layout.
  if command -v pdftotext >/dev/null 2>&1; then
    medium_screen=0
    if ! medium="$(layout_fixture_medium "$tex")"; then
      echo "  UNREADABLE MEDIUM: $tex names no single print or screen medium in"
      echo "    its class options, so its furniture was checked as print."
      fail=1
    elif [ "$medium" = screen ]; then
      medium_screen=1
    fi

    furniture_label="$(assertions_get "$base" running-label)"

    furniture_fail=0
    page_one_label_count=0
    if assertions_has "$base" page-one-label-once; then
      # The display title and running title are intentionally identical. Page
      # one must contain the display title once, not a second copy in a header.
      page_one_label_count=1
    fi
    for (( n = 1; n <= pages; n++ )); do
      page_text="$(text_page "$out/$base.pdf" "$n")"

      # Folio. Absent on every page under `screen`; under `print` absent from a
      # one-page document and present on every page otherwise. The `screen`
      # assertion is not vacuous: the same fixture under `print` would emit
      # `Page N of M` on each of its pages.
      #
      # Each of the three branches below reads the predicate's status three
      # ways (#398). The `screen` branches are why: there a check that
      # could not run used to be indistinguishable from a clean page, so the
      # fixture passed having asserted nothing. `state 0/1` is the verdict;
      # anything else is the absence of one, and fails on its own terms.
      if [ "$medium_screen" -eq 1 ]; then
        text_matches "$page_text" 'Page [0-9]+ of [0-9]+'; state=$?
        if [ "$state" -eq 0 ]; then
          echo "  UNEXPECTED SCREEN FOLIO on page $n"; furniture_fail=1
        elif [ "$state" -ne 1 ]; then
          echo "  UNCHECKABLE SCREEN FOLIO on page $n: no page text"; furniture_fail=1
        fi
      elif [ "$pages" -eq 1 ]; then
        text_contains "$page_text" "Page 1 of 1"; state=$?
        if [ "$state" -eq 0 ]; then
          echo "  UNEXPECTED SINGLE-PAGE FOLIO"; furniture_fail=1
        elif [ "$state" -ne 1 ]; then
          echo "  UNCHECKABLE SINGLE-PAGE FOLIO: no page text"; furniture_fail=1
        fi
      else
        text_contains "$page_text" "Page $n of $pages"; state=$?
        if [ "$state" -eq 1 ]; then
          echo "  MISSING FOLIO: Page $n of $pages"; furniture_fail=1
        elif [ "$state" -ne 0 ]; then
          echo "  UNCHECKABLE FOLIO on page $n: no page text"; furniture_fail=1
        fi
      fi

      # Running header, from page two onwards.
      if [ "$pages" -gt 1 ] && [ "$n" -gt 1 ]; then
        text_contains "$page_text" "$furniture_label"; state=$?
        if [ "$medium_screen" -eq 1 ]; then
          if [ "$state" -eq 0 ]; then
            echo "  UNEXPECTED SCREEN RUNNING HEADER on page $n: $furniture_label"
            furniture_fail=1
          elif [ "$state" -ne 1 ]; then
            echo "  UNCHECKABLE SCREEN RUNNING HEADER on page $n: no page text"
            echo "    or no label for $base; nothing was asserted."
            furniture_fail=1
          fi
        elif [ "$state" -eq 1 ]; then
          echo "  MISSING RUNNING HEADER on page $n: $furniture_label"
          furniture_fail=1
        elif [ "$state" -ne 0 ]; then
          echo "  UNCHECKABLE RUNNING HEADER on page $n: no page text or no"
          echo "    label for $base; nothing was asserted."
          furniture_fail=1
        fi
      fi
      if [ "$pages" -gt 1 ] && [ "$n" -eq 1 ]; then
        layout_page_one_label "$page_text" "$furniture_label" \
          "$page_one_label_count" "$base" || furniture_fail=1
      fi
    done
    if [ "$furniture_fail" -ne 0 ]; then
      fail=1
    elif [ "$medium_screen" -eq 1 ]; then
      echo "  medium=screen: no folio or running header on any page"
    elif [ "$pages" -eq 1 ]; then
      echo "  single-page furniture suppressed"
    else
      echo "  multi-page folios and running headers present"
    fi

    if assertions_has "$base" contact-wrap; then
      layout_contact_wrap "$(text_extract "$out/$base.pdf" -layout)" "$base" || fail=1
    fi
    if assertions_has "$base" blank-fields; then
      # A second build with three fields blanked, compared with this one
      # (#689); see letter_blank_fields above.
      letter_blank_fields "$tex" "$base" || fail=1
    fi

    # Keep-together page-break policy (#145). These fixtures place
    # headings and bullet lists across a page boundary on purpose.
    case " $(assertions_keys "$base") " in
      *" keep-together "*)
        if [ "$pages" -lt 2 ]; then
          echo "  EXPECTED a page break to exercise, got $pages page(s)"
          fail=1
        fi

        keep_fail=0

        # No list may be split leaving a single typeset line of it on a page
        # (#562, #564). A page carrying one item of the split list is
        # legal when that item wraps, so the lone item's lines are counted,
        # from the hanging indent its continuation rows start at; see
        # list-remnant.awk. The `orphan-probe' fixtures mark the list under test so
        # its items can be counted apart from the filler bullets sharing the
        # same page; the remaining fixtures hold a single list, so every bullet
        # belongs to it.
        item_pattern='^•'
        if assertions_has "$base" orphan-probe; then
          item_pattern='^• Probe'
        fi
        for (( n = 1; n <= pages; n++ )); do
          # Any status but 0 means the page was not read, or the lone item's
          # indent could not be, and either must not report "no orphaned
          # bullet" (#398). The capture carries CDTEXT_UNAVAILABLE when
          # pdftotext could not run, which the script answers with 2.
          page_layout="$(text_page "$out/$base.pdf" "$n" -bbox-layout)"
          remnant="$(awk -v item="$item_pattern" -f "$here/list-remnant.awk" \
                       <<< "$page_layout")"
          state=$?
          IFS=$'\t' read -r items item_lines item_text <<< "$remnant"
          if [ "$state" -ne 0 ] || [ -z "$items" ]; then
            echo "  UNCHECKABLE ORPHANED BULLET: page $n of $base yielded no"
            echo "    readable line geometry, so its remnant was never measured."
            keep_fail=1
          elif [ "$items" -eq 1 ] && [ "$item_lines" -eq 1 ]; then
            echo "  ORPHANED BULLET: page $n carries a single-line remnant of the"
            echo "    split list: $item_text"
            keep_fail=1
          fi
        done

        # A heading must not be separated from the material it introduces.
        # Each fixture declares its own requirements as
        #   % KEEPTOGETHER: <text a> ||| <text b>
        # meaning both snippets must land on the same page. This covers a
        # section heading stranded from its first entry, an entry heading
        # stranded from its body, and an entry heading whose own two lines
        # would otherwise split across the break.
        directives="$(sed -n 's/^% KEEPTOGETHER:[[:space:]]*//p' "$tex")"
        while IFS= read -r directive; do
          [ -n "$directive" ] || continue
          a="${directive%%|||*}"; b="${directive#*|||}"
          a="$(printf '%s' "$a" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
          b="$(printf '%s' "$b" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
          page_a=0; page_b=0; keep_unchecked=0
          for (( n = 1; n <= pages; n++ )); do
            page_text="$(text_page "$out/$base.pdf" "$n")"
            text_contains "$page_text" "$a"; state=$?
            [ "$state" -eq 0 ] && page_a="$n"
            [ "$state" -gt 1 ] && keep_unchecked=1
            text_contains "$page_text" "$b"; state=$?
            [ "$state" -eq 0 ] && page_b="$n"
            [ "$state" -gt 1 ] && keep_unchecked=1
          done
          if [ "$keep_unchecked" -ne 0 ]; then
            # Distinguished from NOT FOUND deliberately: a page whose text
            # could not be extracted cannot support either verdict, and
            # reporting it as "not found" is a claim about a document that was
            # never read (#398).
            echo "  UNCHECKABLE KEEPTOGETHER: a page of $base yielded no text,"
            echo "    so '$a' / '$b' were never located."
            keep_fail=1
          elif [ "$page_a" -eq 0 ] || [ "$page_b" -eq 0 ]; then
            echo "  KEEPTOGETHER TEXT NOT FOUND: '$a' / '$b'"; keep_fail=1
          elif [ "$page_a" -ne "$page_b" ]; then
            echo "  SPLIT ACROSS PAGES ($page_a vs $page_b): '$a' / '$b'"
            keep_fail=1
          fi
        done <<EOF
$directives
EOF

        if [ "$keep_fail" -ne 0 ]; then
          fail=1
        else
          echo "  no stranded heading and no orphaned bullet at any break"
        fi
        ;;
    esac

    # No page may end with a section heading (#333). The penalty that used
    # to forbid the break after the section rule is gone, replaced by a bound
    # applied before the heading, so this is the failure mode that bound exists
    # to prevent and it needs asserting rather than eyeballing.
    #
    # This runs for every fixture, not only the `keep-together' ones, and needs no
    # per-fixture bookkeeping: the section titles are read out of the source the
    # fixture typesets, so a fixture that gains a section is covered the moment
    # it does. The KEEPTOGETHER directives cannot do this job — they assert the
    # particular pairs a fixture happens to declare, and a heading stranded at
    # the foot of a page is a property of every page boundary in every fixture.
    #
    # \CDossierSubsection is collected with \CDossierSection (#337). It is the
    # same failure — a heading alone at the foot of a page, introducing nothing —
    # and \CDossierSubsectionNeedLines is the bound that prevents it, so it needs
    # the same assertion rather than a second one. layout_heading_titles says
    # which files are read and why one pattern serves both spellings.
    sections="$(layout_heading_titles "$tex")"
    if [ -n "$sections" ] && [ "$pages" -gt 1 ]; then
      stranded="$(layout_stranded_headings "$out/$base.pdf" "$pages" "$sections")"
      state=$?
      if [ "$state" -ne 0 ]; then
        echo "  UNCHECKABLE SECTION HEADINGS: a page of $base yielded no text"
        fail=1
      elif [ -n "$stranded" ]; then
        while IFS="$(printf '\t')" read -r n sec; do
          echo "  STRANDED SECTION HEADING: page $n ends with '$sec'"
        done <<EOF
$stranded
EOF
        fail=1
      else
        echo "  no page ends with a section heading"
      fi
    fi

    # Negative control for the check above (#744).
    #
    # For most of its life that check read no section heading at all: its
    # pattern could not match \CDossierSection, and every fixture printed
    # nothing where a stranded heading would have been reported. Nothing failed,
    # because the bounds were keeping headings off the page foot anyway, so a
    # check that cannot see and a page with nothing to see read alike.
    #
    # A fixture carrying
    #
    #   % STRANDCONTROL: <title>
    #
    # declares that with the heading bounds off — \CDossierSectionNeedLines and
    # \CDossierSubsectionNeedLines at 0 — the heading <title> ends a page. The
    # runner rebuilds it that way and requires the check to report <title> by
    # name. The shipped values are untouched: the control sets them in a
    # wrapper, as the club/widow control does its penalties, and is built twice
    # so its folio reads `Page N of M' and is skipped as furniture.
    strand_declared="$(sed -n 's/^% STRANDCONTROL:[[:space:]]*//p' "$tex" | head -1)"
    if [ -n "$strand_declared" ]; then
      sc="$control_dir/$base-strand"
      {
        printf '\\AddToHook{begindocument/before}'
        printf '{\\CDossierSectionNeedLines=0 \\CDossierSubsectionNeedLines=0 }\n'
        printf '\\input{%s}\n' "$tex"
      } > "$sc.tex"
      if ! runner_lualatex 2 "$sc.stdout" -output-directory="$control_dir" "$sc.tex"; then
        echo "  STRAND CONTROL FAILED TO COMPILE (see $sc.log)"; fail=1
      else
        sc_pages="$(grep -oE 'Output written on .*\(([0-9]+) page' "$sc.log" \
                    | grep -oE '\(([0-9]+) page' | grep -oE '[0-9]+' | tail -1)"
        sc_seen="$(layout_stranded_headings "$sc.pdf" "${sc_pages:-0}" "$sections" \
                   | cut -f2)"
        if [ "${sc_pages:-0}" -lt 2 ]; then
          echo "  UNCHECKABLE STRAND CONTROL: the control build produced"
          echo "    ${sc_pages:-no} page(s), so no page boundary was examined."
          fail=1
        elif text_contains_line "$sc_seen" "$strand_declared"; then
          echo "  negative control fired: '$strand_declared' stranded with the bounds at 0"
        else
          echo "  STRAND NEGATIVE CONTROL DID NOT FIRE: this fixture declares"
          echo "    '$strand_declared' stranded with \\CDossierSectionNeedLines and"
          echo "    \\CDossierSubsectionNeedLines at 0, and the check reported"
          echo "    '${sc_seen:-nothing}'. Its clean result above is therefore not"
          echo "    evidence of anything. Check first that the title pattern in"
          echo "    layout_heading_titles still matches the heading's spelling,"
          echo "    then re-derive the fixture's entry count."
          fail=1
        fi
      fi
    fi
  else
    echo "  PDFTOTEXT ABSENT: no check that reads the page text was made"; fail=1
  fi

  # Page fill — the other half of the page-break policy (#334).
  #
  # Everything above asserts that material stays *together*. Not one of those
  # assertions can fail on a page that is half empty, and for documents whose
  # entire constraint is a page limit that is the more important half. It sits
  # here, beside the keeps, so the two halves are read and maintained together.
  #
  # The measurement comes from `\tracingpages` in the log rather than from the
  # PDF, so it needs no poppler and runs wherever this suite runs. page-fill.awk
  # documents the trace and the two non-obvious things about reading it.
  #
  # Two page kinds are skipped, and skipping them is not a weakening:
  #   - the last page, because a short last page is normal and says nothing;
  #   - an `eject` page, one the fixture source ended itself with `\newpage`.
  #     Several fixtures do that, and their page-one fill runs from 26%
  #     to 54% purely because their source says so. A threshold that counted
  #     them would fail those fixtures for behaving exactly as written.
  fill_records="$(awk -f "$here/page-fill.awk" "$out/$base.log")"
  # guard-ok: compared against $pages, derived independently from the log, so a
  # parse that finds nothing reports 0 against a non-zero page count and fails.
  fill_pages="$(printf '%s\n' "$fill_records" | grep -c '.' || true)"
  if [ "$fill_pages" -ne "$pages" ]; then
    echo "  PAGE-FILL PARSE MISMATCH: $fill_pages record(s) for $pages page(s)."
    echo "    page-fill.awk identifies a page by TeX's own shipout marker, and"
    echo "    that rule no longer matches this log. Fix the parser rather than"
    echo "    relaxing the check: a parser that finds no page reports no hole,"
    echo "    which looks identical to a corpus that has none."
    fail=1
  else
    echo "  page fill: $(printf '%s\n' "$fill_records" | awk -F'\t' '
      { tag = $6; if ($10 == 1) tag = tag ",last"
        printf "%s%s %.1f%% (%s)", (NR > 1 ? ", " : ""), $1, $4, tag }
      END { print "" }')"

    # The enforcement hook. `$page_fill_min` above carries the global floor and
    # the reasoning for its value.
    #
    # A fixture may declare an accepted state below that floor with
    #
    #   % PAGEFILLFLOOR: <pct>
    #
    # the way fixtures already declare STRETCHCONTROL and CLUBWIDOWCONTROL. The
    # exemption then lives in the fixture that owns it, where whoever next
    # changes that family's pagination will see it, rather than inside a global
    # number quietly chosen low enough to accommodate it.
    #
    # A declaration nobody needs any more is a hole in the guard that reports
    # nothing, so it is held to account the same way its neighbors are: when
    # every governed page of a declaring fixture clears the *global* floor, the
    # declaration has expired and the run fails asking for its removal.
    fixture_floor="$(sed -n 's/^% PAGEFILLFLOOR:[[:space:]]*//p' "$tex" | head -1)"
    effective_floor="${fixture_floor:-$page_fill_min}"
    if [ -n "$fixture_floor" ]; then
      echo "  declared page-fill floor: ${fixture_floor}% (global ${page_fill_min:-none})"
    fi

    fill_fail=0
    floor_still_needed=0
    # `goal`, `used`, and `nxt` are positional placeholders, not oversights:
    # `read` fills by position, and the columns this loop does use sit after
    # them, so they cannot be dropped without renumbering the record.
    # shellcheck disable=SC2034
    while IFS="$(printf '\t')" read -r pg goal used pct pen kind nxt atom blank last; do
      [ -n "$pg" ] || continue
      if [ "$last" -eq 1 ] || [ "$kind" = "eject" ]; then continue; fi
      [ -n "$page_fill_min" ] || continue
      if awk -v a="$pct" -v b="$page_fill_min" 'BEGIN { exit !(a < b) }'; then
        floor_still_needed=1
      fi
      if awk -v a="$pct" -v b="$effective_floor" 'BEGIN { exit !(a < b) }'; then
        echo "  PAGE UNDERFILLED: page $pg is ${pct}% of its goal (${blank}pt blank),"
        echo "    below the ${effective_floor}% floor. Break kind '$kind' at penalty $pen."
        if [ "$atom" != "-" ]; then
          echo "    The next candidate was ${atom}pt further on: that is the atom"
          echo "    that did not fit, and the size any fix has to find room for."
        else
          echo "    Nothing was rejected, so the hole is not an atom that did not"
          echo "    fit — a policy rule ended this page early."
        fi
        fill_fail=1
      fi
    done <<EOF
$fill_records
EOF

    if [ -n "$page_fill_min" ] && [ -n "$fixture_floor" ] \
       && [ "$floor_still_needed" -eq 0 ]; then
      echo "  EXPIRED PAGE-FILL FLOOR: this fixture declares ${fixture_floor}%, but"
      echo "    every page it governs now clears the ${page_fill_min}% global floor."
      echo "    Delete the % PAGEFILLFLOOR line rather than leaving it in place: a"
      echo "    declared exemption nobody needs still suppresses the global floor"
      echo "    for this fixture, and suppresses it silently."
      fill_fail=1
    fi

    [ "$fill_fail" -eq 0 ] || fail=1
  fi

  # List label edges (#688, #750). A fixture carrying
  #
  #   % LABELEDGE: <n>
  #
  # declares a document that prints <n> list labels, of the shape `N)' or of
  # the shape its `% LABELPATTERN:' line names, and every one of them must
  # start at or inside the text edge. The label box of
  # CDossierPublications was once sized from `1)' alone, so from `10)' on each
  # label sat a digit's width in the margin; nothing overflowed and the log
  # was clean, so only the word geometry shows it. label-edge.awk owns the
  # geometry. The declared count is the positive control: a build that printed
  # fewer labels, or none, fails rather than passing with nothing to check.
  label_declared="$(sed -n 's/^% LABELEDGE:[[:space:]]*//p' "$tex" | head -1)"
  label_pattern="$(sed -n 's/^% LABELPATTERN:[[:space:]]*//p' "$tex" | head -1)"
  if [ -n "$label_declared" ]; then
    if ! command -v pdftotext >/dev/null 2>&1; then
      echo "  UNCHECKABLE LABEL EDGES: pdftotext is absent"; fail=1
    else
      layout_label_edges "$(pdftotext -bbox "$out/$base.pdf" -)" \
        "$label_declared" "$label_pattern" || fail=1
    fi
  fi

  case " $(assertions_keys "$base") " in
    *" two-page "*)
      if [ "$pages" -lt 2 ]; then
        echo "  EXPECTED at least two pages, got $pages"; fail=1
      else
        echo "  spans multiple pages as intended"
      fi

      # Typographic page-break quality (#171): no hyphenated word split
      # across a page break, and no single line of a paragraph stranded at a
      # page boundary. Both are decided from per-word coordinates rather than
      # extracted text — see page-break-check.awk for why text-based tests
      # fail here in both directions.
      #
      # The broken-word check applies to every family. The club/widow checks
      # are enabled only for letter and statement, matching the split
      # the manual's "Pagination" already draws: resume and CV are
      # entry-structured and governed by the structural keep-together
      # penalties, and their entry headings and datelines end without
      # sentence punctuation exactly as an unfinished prose line does, so a
      # paragraph-remnant assertion is not meaningful over that content.
      if command -v pdftotext >/dev/null 2>&1; then
        prose=0
        assertions_has "$base" prose-breaks && prose=1

        if layout_page_breaks "$(text_extract "$out/$base.pdf" -bbox)" \
             "$furniture_label" "$prose" "$base"; then
          if [ "$prose" -eq 1 ]; then
            echo "  no hyphen-split, widow, or club line at page breaks"
          else
            echo "  no hyphen-split at page breaks"
          fi
        else
          fail=1
        fi

        # Negative control for the club/widow check itself (#348).
        #
        # A clean result above is evidence only if the check can report a dirty
        # one, and for most of this suite's life it could not: its paragraph
        # boundary threshold sat above the gap `\parskip` actually produces, so
        # it saw each page as one paragraph and never fired. Nothing failed,
        # because the penalties were forbidding the breaks anyway — a detector
        # that cannot detect and a document with nothing to detect print the
        # same thing.
        #
        # A fixture carrying
        #
        #   % CLUBWIDOWCONTROL: <KIND>
        #
        # declares that permitting the break — \clubpenalty and \widowpenalty
        # at 0, which is every value below 10000, since the penalty is a
        # boolean here (#342) — strands a line it names. The runner rebuilds it
        # that way and requires <KIND> to be reported. The shipped classes are
        # untouched: the control sets the parameters in a wrapper.
        #
        # This is what makes the threshold in page-break-check.awk owned rather
        # than merely present. At the old 1.35 the declared CLUB is not
        # reported and this control fails.
        cw_declared="$(sed -n 's/^% CLUBWIDOWCONTROL:[[:space:]]*//p' "$tex" | head -1)"
        if [ -n "$cw_declared" ] && [ "$prose" -eq 1 ]; then
          cwc="$control_dir/$base-club-widow"
          {
            printf '\\AddToHook{begindocument/before}'
            printf '{\\clubpenalty=0 \\widowpenalty=0 }\n'
            printf '\\input{%s}\n' "$tex"
          } > "$cwc.tex"
          if ! runner_lualatex 1 "$cwc.stdout" \
               -output-directory="$control_dir" "$cwc.tex"; then
            echo "  CLUB/WIDOW CONTROL FAILED TO COMPILE (see $cwc.log)"; fail=1
          else
            cw_seen="$(pdftotext -bbox "$cwc.pdf" - \
              | awk -v furniture="$furniture_label" -v prose=1 \
                    -f "$here/page-break-check.awk" | cut -f1 | sort -u)"
            text_contains_line "$cw_seen" "$cw_declared"; state=$?
            if [ "$state" -eq 0 ]; then
              echo "  negative control fired: $cw_declared with the penalties permitted"
            elif [ "$state" -gt 1 ]; then
              echo "  UNCHECKABLE CLUB/WIDOW CONTROL: the control build produced"
              echo "    no comparable result, so its firing was never established."
              fail=1
            else
              echo "  CLUB/WIDOW NEGATIVE CONTROL DID NOT FIRE: this fixture"
              echo "    declares $cw_declared with \\clubpenalty and \\widowpenalty"
              echo "    at 0, and the check reported '${cw_seen:-nothing}'. Its clean"
              echo "    result above is therefore not evidence of anything."
              echo "    Check the paragraph-gap threshold in page-break-check.awk"
              echo "    first: raising it past the gap \\parskip produces makes"
              echo "    every paragraph boundary invisible and every fixture pass."
              fail=1
            fi
          fi
        fi
      else
        echo "  PDFTOTEXT ABSENT: the page-break quality check was not made"; fail=1
      fi
      ;;
  esac
  return "$fail"
}

# --------------------------------------------------------------------------
# The two drivers. Same fixtures, same order; the only difference is how many
# are in flight, and — for the parallel one — the accounting assertion that a
# fixture which left no verdict is a failure rather than a smaller denominator.
#
# $control_dir needs no protection from the fan-out. Its cleanup is an EXIT
# trap, and a trap does not fire in a background subshell: measured on both
# bash 5.3 and the macOS /bin/bash 3.2 this suite has to run under, it fires
# once, in the parent, after `wait`. The wrappers written into it are named
# per fixture already, so no two workers share a path there either.

fail=0

# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
scratch="$root/build/fanout/layout"
rm -rf "$scratch"
mkdir -p "$scratch" || { echo "cannot create $scratch" >&2; exit 2; }

# Required on both paths, before any fixture compiles (#693): a nullfont run
# produces no overfull box, no stranded heading, and no underfull page, so it
# passes every assertion above having typeset nothing. Under fan-out it matters
# twice over: several LuaLaTeX processes racing to build a cold luaotfload cache
# is when it goes wrong.
fanout_warm_fonts "$scratch" || exit 1
echo

layout_controls
[ "$controls_failed" -eq 0 ] || fail=1

if [ "$jobs" -eq 1 ]; then
  for tex in "${fixtures[@]}"; do
    layout_fixture "$tex" || fail=1
  done
else
  fanout_reset
  for tex in "${fixtures[@]}"; do
    fanout_add "${tex%.tex}" "layout_fixture '$tex'" || exit 2
  done

  echo "fixture concurrency: $jobs at a time (serial in \`make check\`)"
  echo
  fanout_run "$jobs" "$scratch"
  fanout_gather "$scratch"
  fanout_replay "$scratch"
  fanout_account fixtures || fail=1
  for (( i = 0; i < ${#fixtures[@]}; i++ )); do
    case "${fanout_states[$i]}" in
      FAILED*) fail=1 ;;
    esac
  done
fi

echo
[ "$fail" -eq 0 ] && echo "ALL LAYOUT FIXTURES PASSED$scope_note" \
                  || echo "LAYOUT FIXTURES FAILED$scope_note"
exit "$fail"
