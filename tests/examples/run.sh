#!/usr/bin/env bash
# run.sh — build every shipped example and check properties that hold for any
# content (#780).
#
# WHAT THIS IS
#
# The examples under examples/ are what a user copies first, and until this
# runner most of them were tested only for "it compiled". This runner builds
# each one and asserts properties the suites already assert on their own
# fixtures:
#
#   1. it builds: latexmk -g, -halt-on-error, exit 0 (tests/smoke/run.sh);
#   2. its LuaLaTeX log carries no warning, missing character, font
#      substitution, or overfull box outside the smoke runner's allowlist
#      (tests/smoke/run.sh, tests/extraction/run.sh);
#   3. its Biber log, when it has one, carries no WARN or ERROR line
#      (tests/bibliography/run.sh);
#   4. its extracted text is not empty and holds no U+FFFD or Private Use Area
#      code point (tests/extraction/run.sh, through tests/lib/text.sh);
#   5. its PDF carries no /ActualText span (tests/extraction/run.sh, #72);
#   6. a second build of it, from the same sources into another directory,
#      is byte-identical to the first (#780).
#
# WHAT IT DELIBERATELY DOES NOT DO
#
# It takes no baseline from an example: no extracted text, no page count, no
# string. tests/bibliography/run.sh's header gives the reason (#319): a
# baseline extracted from examples/ turns red on any edit to an example's
# prose, and the test's meaning decays from "the behaviour is correct" to "the
# example is unchanged". Every property above holds whatever the example says,
# so the examples stay free to change.
#
# WHICH FILES
#
# Every .tex file under examples/, found on disk rather than from the Makefile's
# lists, so a new example is checked without being registered anywhere. The
# two profiles under examples/profiles/ are inputs, not documents, and are left
# out. Every .tex file under templates/ joins the same search (#280);
# tests/examples/blocks.sh checks what each template's comments claim.
#
# Each example builds from the repository root, as `make <example>` builds it,
# because the examples' \input and \addbibresource paths are root-relative.
# The build is uncompressed, so property 5 can read the PDF with grep, as
# tests/extraction/run.sh does; compression changes no rendered or extracted
# text.
#
# REPRODUCIBILITY, AND WHAT IT TAKES
#
# Both builds of property 6 run under a fixed SOURCE_DATE_EPOCH, which fixes
# the PDF's /CreationDate, /ModDate, and /ID, and under a fixed random seed.
# The seed is needed for a tagged document only: tagpdf names its user
# namespace with a UUID drawn by \int_rand, and the engine's seed follows
# the clock whatever SOURCE_DATE_EPOCH or FORCE_SOURCE_DATE says. Measured on
# 2026-12-02 on macOS with TeX Live 2026: under the date alone, ten examples
# built identically and letter-industry, the one with tagging=on, differed
# by 30 bytes in that UUID; with the seed as well, all eleven were identical.
# So the check holds for a user who fixes both, not for one who sets only
# SOURCE_DATE_EPOCH on a tagged document.
#
# Run from anywhere.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
out="$root/build/example-test"

# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"

# The smoke runner's allowlist, unchanged, so an example is held to the same
# log as a smoke fixture.
allow='not available for font|Ligatures=CommonOff|ContextualOff, DiscretionaryOff|Neither unicode-math nor lua-unicode-math|rerun|Reading font info|geometry|hyperref|fancyhdr'

cd "$root" || exit 1

examples=()
roots=(examples)
[ -d templates ] && roots+=(templates)
while IFS= read -r f; do
  examples+=("$f")
done <<EOF
$(find "${roots[@]}" -name '*.tex' ! -path 'examples/profiles/*' | LC_ALL=C sort)
EOF

if [ "${#examples[@]}" -eq 0 ] || [ -z "${examples[0]}" ]; then
  echo "FAIL: found no example under ${roots[*]}, so nothing was checked."
  exit 1
fi

# Every build writes to one directory, so two examples with one base name
# would overwrite each other's PDF and log and be checked as one.
dupes="$(for f in "${examples[@]}"; do basename "$f" .tex; done | sort | uniq -d)"
if [ -n "$dupes" ]; then
  echo "FAIL: two examples share a base name, and their builds would collide:"
  printf '%s\n' "$dupes" | sed 's/^/  /'
  exit 1
fi

# Checked before the first build, as tests/extraction/run.sh does: without
# Poppler property 4 would read nothing and report nothing.
if ! command -v pdftotext > /dev/null 2>&1; then
  echo "pdftotext (Poppler) is required: property 4 reads each example's text."
  exit 1
fi

again="$out/again"
mkdir -p "$out" "$again" || exit 1

# The glyph guard (#693): one small build that must prove it typeset real
# glyphs, so a nullfont run cannot pass property 4 with text it never set.
# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
fanout_warm_fonts "$root/build/glyph-guard/example-test" || exit 1

uncompressed='\pdfvariable compresslevel=0 \pdfvariable objcompresslevel=0'
pretex="$uncompressed \\setrandomseed 1"
export SOURCE_DATE_EPOCH=1700000000
fail=0
checked=0

for tex in "${examples[@]}"; do
  base="$(basename "$tex" .tex)"
  echo "== $tex =="
  bad=0

  # 1. It builds.
  if ! latexmk -g -lualatex -interaction=nonstopmode -halt-on-error \
       -usepretex="$pretex" -output-directory="$out" "$tex" \
       > "$out/$base.stdout" 2>&1; then
    echo "  BUILD FAILED (see $out/$base.log)"
    fail=1
    continue
  fi
  if [ ! -s "$out/$base.pdf" ] || [ ! -f "$out/$base.log" ]; then
    echo "  BUILD LEFT NO PDF OR LOG in $out"
    fail=1
    continue
  fi
  checked=$((checked + 1))

  # 2. The LuaLaTeX log.
  unexpected="$(grep -iE 'Warning:|Missing character|Font shape.*undefined|substituting|Overfull' \
                  "$out/$base.log" | grep -viE "$allow" || true)"
  if [ -n "$unexpected" ]; then
    echo "  UNEXPECTED LOG LINES:"
    printf '%s\n' "$unexpected" | sed 's/^/    /'
    bad=1
  else
    echo "  log clean (allowlisted warnings only)"
  fi

  # 3. The Biber log, for an example that has a bibliography.
  if [ -f "$out/$base.blg" ]; then
    biber_lines="$(grep -Ei '(^| - )(WARN|ERROR) -' "$out/$base.blg" || true)"
    if [ -n "$biber_lines" ]; then
      echo "  BIBER WARNINGS/ERRORS:"
      printf '%s\n' "$biber_lines" | sed 's/^/    /'
      bad=1
    else
      echo "  Biber log clean"
    fi
  fi

  # 4. The extracted text. A failed extraction is a failure of its own, never
  # an empty text that passes.
  if ! text="$(pdftotext -enc UTF-8 "$out/$base.pdf" -)"; then
    echo "  PDFTOTEXT FAILED on $out/$base.pdf: the text was not checked"
    bad=1
  elif [ -z "$(printf '%s' "$text" | tr -d '[:space:]\f')" ]; then
    echo "  EMPTY EXTRACTED TEXT: the PDF has no text layer"
    bad=1
  else
    report="$(text_bad_codepoints "$text")"
    case "$?" in
      1) echo "  text well-formed: no U+FFFD, no U+E000-U+F8FF" ;;
      0)
        echo "  MALFORMED EXTRACTED TEXT:"
        printf '%s\n' "$report" | sed 's/^/    /'
        echo "    See docs/ATS-EXTRACTION.md and issue #514."
        bad=1
        ;;
      *)
        echo "  UNCHECKABLE EXTRACTED TEXT: the code-point scan could not run."
        echo "    This is not a clean result. See tests/lib/text.sh and #398."
        bad=1
        ;;
    esac
  fi

  # 5. No /ActualText. -a, because grep otherwise reports one "Binary file
  # matches" line for the whole PDF.
  if grep -qa '/ActualText' "$out/$base.pdf"; then
    echo "  /ActualText PRESENT — see issue #72."
    bad=1
  else
    echo "  no /ActualText spans"
  fi

  # 6. A second build, into a directory of its own, is byte-identical.
  if ! latexmk -g -lualatex -interaction=nonstopmode -halt-on-error \
       -usepretex="$pretex" -output-directory="$again" "$tex" \
       > "$again/$base.stdout" 2>&1; then
    echo "  SECOND BUILD FAILED (see $again/$base.log)"
    bad=1
  elif cmp -s "$out/$base.pdf" "$again/$base.pdf"; then
    echo "  second build byte-identical"
  else
    n="$(cmp -l "$out/$base.pdf" "$again/$base.pdf" 2>/dev/null | wc -l | tr -d ' ')"
    echo "  NOT REPRODUCIBLE: two builds differ in $n bytes"
    echo "    ($out/$base.pdf, $again/$base.pdf)"
    bad=1
  fi

  [ "$bad" -eq 0 ] || fail=1
done

echo
# Every example must have been built and checked: a build that failed is
# already a failure, and this names a count that came up short for any other
# reason.
if [ "$checked" -ne "${#examples[@]}" ]; then
  echo "checked $checked of ${#examples[@]} examples"
  fail=1
fi
if [ "$fail" -eq 0 ]; then
  echo "ALL ${#examples[@]} EXAMPLES PASSED"
else
  echo "EXAMPLE PROPERTIES FAILED"
fi
exit "$fail"
