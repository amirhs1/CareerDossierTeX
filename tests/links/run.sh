#!/usr/bin/env bash
# run.sh — CareerDossierTeX copy-paste integrity runner (#294)
#
# A URL or an e-mail address must not pick up extraction whitespace inside a
# visual line, and when it legitimately wraps, concatenating its ordered line
# fragments must reproduce the exact address. That pair is the checkable form
# of "it survives copy-and-paste", and it is a typesetting property, not a
# text one: Poppler's extractor starts a new word when the spacing between two
# characters exceeds 0.1x the font size (current Poppler; the runner prints
# `pdftotext -v' so each run records the version that judged it), so a URL
# whose breakpoints were stretched by a justified line extracts as
# `https : / / example . invalid /' while the rendered page looks untouched.
# What this suite proves is scoped to that extraction model; the PDFKit
# baselines in tests/extraction/ are the second consumer the project checks.
#
# Each fixture declares the tokens that must stay atomic in its own header:
#
#   % LINKTOKEN: <the exact visible text that must not split>
#   % LINKEXPECT: split          (optional; default `intact')
#
#   % LINKWRAP: <a LINKTOKEN that must wrap across a line break>
#
# A fixture built to judge a wrapped address declares LINKWRAP, so an edit that
# makes the address fit on one line fails instead of passing on an easier case.
#
# `LINKEXPECT: split` marks a negative control — a fixture built to break the
# property on purpose, which must be reported as split. It is what keeps the
# rest of the suite from passing vacuously. It manufactures the over-threshold
# gap with a rigid muskip rather than by provoking justification into producing
# one, because the latter lands within a point or two of the threshold and fell
# on opposite sides of it on the two supported toolchains.
#
# The decision is made from `pdftotext -bbox` coordinates by link-token-check.awk,
# which is where the wrap-versus-split distinction lives; see its header for why
# extracted text cannot make that call.
#
# Each fixture's header names the site or the kind of address it covers.
#
# Requirements: lualatex and pdftotext (Poppler) for every fixture; latexmk and
# Biber additionally for the two `*-bibliography-*` fixtures, which are the ones
# that exercise the only site with stretchable URL glue. When Biber is missing
# those two are skipped with a notice and the runner says so in its summary — a
# pass without them is not a pass of the negative control.
# Run from anywhere; the repository root is placed on TEXINPUTS. Every output,
# the PDFs and logs and the .stdout and .tokens scratch, goes to build/links/,
# never beside the fixtures (#586); the working directory stays here, so a
# fixture's relative \input still resolves against this directory.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
out="$root/build/links"
mkdir -p "$out" || exit 1
cd "$here" || exit 1
export TEXINPUTS="$root:${TEXINPUTS:-}"
fail=0
skipped=""

# The glyph guard (#693): one small build, before any fixture compiles, that
# must prove it typeset real glyphs. A nullfont build extracts no text, and a
# check that finds no broken URL in no text reads exactly like a pass.
# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# Which fixture is built which way: assertions.txt (#781). A table that names
# a fixture no longer on disk stops the run, so a renamed bibliography fixture
# cannot quietly lose its Biber build.
# shellcheck source=tests/lib/assertions.sh
. "$root/tests/lib/assertions.sh"
assertions_load "$here/assertions.txt" "$here" biber-build || exit 2
# shellcheck source=tests/lib/control.sh
. "$root/tests/lib/control.sh"
fanout_warm_fonts "$root/build/glyph-guard/links" || exit 1

have_biber=1
if ! command -v biber > /dev/null 2>&1 || ! command -v latexmk > /dev/null 2>&1; then
  have_biber=0
fi
if ! command -v pdftotext > /dev/null 2>&1; then
  echo "pdftotext (Poppler) is required: this suite decides split-versus-wrap"
  echo "from word bounding boxes and has nothing to assert without it."
  exit 1
fi

# The word-break threshold is an extractor implementation detail, so put the
# extractor's version on record with every verdict (pdftotext -v writes to
# stderr).
pdftotext -v 2>&1 | head -1
echo

# links_overfull <log>: prints the log's overfull boxes. Returns 1 when there
# is one, or when the log could not be read.
links_overfull() {
  local overfull
  overfull="$(runner_log_overfull "$1")"
  case "$?" in
    1) return 0 ;;
    0)
      echo "  OVERFULL BOXES: $(printf '%s\n' "$overfull" | wc -l | tr -d ' ')"
      printf '%s\n' "$overfull" | sed 's/^/    /' | head -5
      ;;
    *) echo "  UNREADABLE LOG: $1 was not scanned for overfull boxes" ;;
  esac
  return 1
}

# links_judge <base> <intact|split> <word boxes>: checks the boxes against the
# tokens in $out/<base>.tokens and $out/<base>.wraps. Returns 1 on a failure.
links_judge() {
  local base="$1" expect="$2" words="$3" fail=0
  local findings missing_rc split_rc missing split_found unwrapped
  if ! findings="$(awk -v tokfile="$out/$base.tokens" \
        -f "$here/link-token-check.awk" <<< "$words")" || [ -z "$findings" ]; then
    echo "  CHECKER ERROR: ${findings:-no findings reported}"; return 1
  fi
  printf '%s\n' "$findings" | sed 's/^/    /'

  text_matches "$findings" '^MISSING'; missing_rc="$?"
  text_matches "$findings" '^SPLIT'; split_rc="$?"
  if [ "$missing_rc" -gt 1 ] || [ "$split_rc" -gt 1 ]; then
    echo "  FINDINGS NOT READABLE: no verdict on $base"; return 1
  fi
  missing=0; split_found=0
  [ "$missing_rc" -eq 0 ] && missing=1
  [ "$split_rc" -eq 0 ] && split_found=1

  if [ -s "$out/$base.wraps" ]; then
    printf '%s\n' "$findings" > "$out/$base.findings"
    if ! unwrapped="$(awk -F'\t' '
          NR == FNR { want[$0] = 1; next }
          $1 == "VERIFIED" && $3 !~ /, 0 wrapped/ { delete want[$2] }
          END { for (t in want) print t }' \
          "$out/$base.wraps" "$out/$base.findings")"; then
      echo "  WRAP CHECK FAILED TO RUN"; fail=1
    elif [ -n "$unwrapped" ]; then
      echo "  DECLARED TO WRAP, BUT NOT REPORTED AS WRAPPED:"
      printf '%s\n' "$unwrapped" | sed 's/^/    /'
      fail=1
    fi
  fi

  if [ "$missing" -eq 1 ]; then
    # Not a copy-paste defect but a broken assertion: the fixture stopped
    # rendering a link it claims to cover, so the token check ran on nothing.
    echo "  DECLARED TOKEN NOT PRESENT IN THE PDF (see MISSING above)"
    fail=1
  fi

  if [ "$expect" = "split" ]; then
    if [ "$split_found" -eq 1 ]; then
      echo "  negative control fired: the raised muskip splits the URL, as it must"
    else
      echo "  NEGATIVE CONTROL DID NOT FIRE: this fixture spreads a URL on purpose,"
      echo "    so the checker reporting it intact means the check is not looking"
      echo "    where it should, or can no longer see the defect. Do not relax it."
      fail=1
    fi
  elif [ "$split_found" -eq 1 ]; then
    echo "  SPLIT TOKEN: a URL or e-mail address is set as several words on one"
    echo "    baseline, so copy-and-paste yields embedded spaces. See the SPLIT"
    echo "    lines above for the pieces."
    fail=1
  elif [ "$missing" -eq 0 ]; then
    echo "  every declared link token is atomic (line wraps excepted)"
  fi
  return "$fail"
}

# The controls: each hands one check above an input that breaks one property.
links_controls() {
  local log="$out/control.log" words
  echo "== controls =="
  printf 'This is LuaHBTeX\n' > "$log"
  control "a log with no overfull box" OK links_overfull "$log"
  printf 'Overfull \\hbox (3.0pt too wide) in paragraph at lines 1--2\n' >> "$log"
  control "a log with an overfull box" "OVERFULL BOXES: 1" links_overfull "$log"

  : > "$out/control.wraps"
  words="$(echo '<page width="612" height="792">'
    control_word 72 100 'https://example.org/present')"
  echo 'https://example.org/present' > "$out/control.tokens"
  control "a declared token that is in the PDF" OK \
    links_judge control intact "$words"
  echo 'https://example.org/absent' >> "$out/control.tokens"
  control "a declared token that is not in the PDF" \
    "DECLARED TOKEN NOT PRESENT IN THE PDF" links_judge control intact "$words"
  echo
}
links_controls
[ "$controls_failed" -eq 0 ] || fail=1

for tex in *.tex; do
  base="${tex%.tex}"
  echo "== $tex =="

  if assertions_has "$base" biber-build; then
    if [ "$have_biber" -eq 0 ]; then
      echo "  SKIPPED: needs latexmk and Biber"
      skipped="$skipped $base"
      continue
    fi
    # These two fixtures are the only ones latexmk builds; runner_latexmk
    # passes -g, so an earlier PDF in $out is never judged in their place.
    if ! runner_latexmk "$out/$base.stdout" -outdir="$out" "$tex"; then
      echo "  BUILD FAILED (see $out/$base.log and $out/$base.blg)"; fail=1; continue
    fi
  else
    # Two passes: the letter families resolve their total-page footer from
    # the .aux, and a first-pass PDF can carry a stale line breaking.
    runner_lualatex 2 "$out/$base.stdout" -output-directory="$out" "$tex"
    case "$?" in
      0) ;;
      1) echo "  COMPILE FAILED (see $out/$base.log)"; fail=1; continue ;;
      *) echo "  RERUN FAILED (see $out/$base.log)"; fail=1; continue ;;
    esac
  fi

  # An overfull line is the other way a link can misbehave under a hostile
  # measure, and it would otherwise hide here: with no stretch available TeX
  # sets the line long rather than spreading the URL. The negative control is
  # exempt — it exists to be badly set.
  expect="$(sed -n 's/^% LINKEXPECT:[[:space:]]*//p' "$tex" | head -1)"
  expect="${expect:-intact}"
  if [ "$expect" = "intact" ]; then
    links_overfull "$out/$base.log" || fail=1
  fi

  # The declared tokens travel to the checker in a file rather than on the
  # command line, so a token containing a shell metacharacter, a quote, or an
  # `=' cannot be mangled on the way.
  sed -n 's/^% LINKTOKEN:[[:space:]]*//p' "$tex" > "$out/$base.tokens"
  sed -n 's/^% LINKWRAP:[[:space:]]*//p' "$tex" > "$out/$base.wraps"
  if [ ! -s "$out/$base.tokens" ]; then
    echo "  NO % LINKTOKEN: DIRECTIVES — the fixture asserts nothing"; fail=1; continue
  fi

  # Reading the PDF and judging its words are separate steps, so a failed
  # extraction is reported as one and never reaches the checker.
  words="$(text_extract "$out/$base.pdf" -bbox)"
  if text_is_unavailable "$words"; then
    echo "  UNREADABLE PDF: pdftotext could not read $out/$base.pdf"; fail=1; continue
  fi
  links_judge "$base" "$expect" "$words" || fail=1
done

echo
if [ -n "$skipped" ]; then
  echo "SKIPPED (Biber or latexmk absent):$skipped"
  echo "The bibliography is the only site with stretchable URL glue, and the"
  echo "negative control lives there — this run did not exercise either."
fi
[ "$fail" -eq 0 ] && echo "ALL LINK-INTEGRITY FIXTURES PASSED" || echo "LINK-INTEGRITY FIXTURES FAILED"
exit "$fail"
