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
#   1. it builds: latexmk -g, -halt-on-error, exit 0;
#   2. its LuaLaTeX log carries no warning, missing character, font
#      substitution, or overfull box outside tests/lib/log-allow.sh;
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
# prose, and the test's meaning decays from "the behavior is correct" to "the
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
# The seed is for a tagged document under a tagpdf release that names its user
# namespace with a random identifier: the engine's seed follows the clock
# whatever SOURCE_DATE_EPOCH says. tagpdf 1.0k draws no such number, so there
# the seed changes nothing. So the check holds for a user who fixes both, not
# for one who sets only SOURCE_DATE_EPOCH on a tagged document.
#
# Run from anywhere.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
out="$root/build/example-test"

# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/log-allow.sh
. "$root/tests/lib/log-allow.sh"
# shellcheck source=tests/lib/control.sh
. "$root/tests/lib/control.sh"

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

# Property 3: no WARN or ERROR line in a Biber log.
example_biber_log() { # <blg>
  local biber_lines
  biber_lines="$(grep -Ei '(^| - )(WARN|ERROR) -' "$1" || true)"
  if [ -n "$biber_lines" ]; then
    echo "  BIBER WARNINGS/ERRORS:"
    printf '%s\n' "$biber_lines" | sed 's/^/    /'
    return 1
  fi
  echo "  Biber log clean"
}

# Property 5: no /ActualText. -a, because grep otherwise reports one "Binary
# file matches" line for the whole PDF.
example_actualtext() { # <pdf>
  if grep -qa '/ActualText' "$1"; then
    echo "  /ActualText PRESENT — see issue #72."
    return 1
  fi
  echo "  no /ActualText spans"
}

# Property 6: two builds are byte-identical.
example_identical() { # <pdf> <second pdf>
  local n
  if cmp -s "$1" "$2"; then
    echo "  second build byte-identical"
    return 0
  fi
  n="$(cmp -l "$1" "$2" 2>/dev/null | wc -l | tr -d ' ')"
  echo "  NOT REPRODUCIBLE: two builds differ in $n bytes"
  echo "    ($1, $2)"
  return 1
}

# The controls: each hands one check above a file that breaks its property.
example_controls() {
  local dir="$out/controls"
  mkdir -p "$dir" || { controls_failed=1; return; }
  echo "== controls =="
  # The form Biber prints on its console, which is the one the check matches. A
  # .blg line opens with `[9] Utils.pm:410> WARN -', which it does not match.
  printf 'INFO - This is Biber\n' > "$dir/clean.blg"
  control "a clean Biber log" OK example_biber_log "$dir/clean.blg"
  printf 'WARN - Entry x is odd\n' > "$dir/warn.blg"
  control "a Biber log with a warning" "BIBER WARNINGS/ERRORS" \
    example_biber_log "$dir/warn.blg"
  printf 'ERROR - Cannot find x.bib\n' > "$dir/error.blg"
  control "a Biber log with an error" "BIBER WARNINGS/ERRORS" \
    example_biber_log "$dir/error.blg"
  printf '%%PDF-1.7\n\200\000/Span<</MCID 0>>BDC\n' > "$dir/one.pdf"
  cp "$dir/one.pdf" "$dir/same.pdf"
  printf '%%PDF-1.7\n\200\000/Span<</ActualText(x)>>BDC\n' > "$dir/other.pdf"
  control "a PDF without /ActualText" OK example_actualtext "$dir/one.pdf"
  control "a PDF with /ActualText" "/ActualText PRESENT" \
    example_actualtext "$dir/other.pdf"
  control "two identical PDFs" OK example_identical "$dir/one.pdf" "$dir/same.pdf"
  control "two different PDFs" "NOT REPRODUCIBLE" \
    example_identical "$dir/one.pdf" "$dir/other.pdf"
  echo
}
example_controls
[ "$controls_failed" -eq 0 ] || fail=1

for tex in "${examples[@]}"; do
  base="$(basename "$tex" .tex)"
  echo "== $tex =="
  bad=0

  # 1. It builds.
  if ! runner_latexmk "$out/$base.stdout" \
       -usepretex="$pretex" -output-directory="$out" "$tex"; then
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
  unexpected="$(runner_log_scan "$out/$base.log" "$LOG_ALLOW")"
  case "$?" in
    1) echo "  log clean (allowlisted warnings only)" ;;
    0)
      echo "  UNEXPECTED LOG LINES:"
      printf '%s\n' "$unexpected" | sed 's/^/    /'
      bad=1
      ;;
    *) echo "  UNREADABLE LOG: $out/$base.log was not scanned"; bad=1 ;;
  esac

  # 3. The Biber log, for an example that has a bibliography.
  if [ -f "$out/$base.blg" ]; then
    example_biber_log "$out/$base.blg" || bad=1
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
        echo "    See ARCHITECTURE.md and issue #514."
        bad=1
        ;;
      *)
        echo "  UNCHECKABLE EXTRACTED TEXT: the code-point scan could not run."
        echo "    This is not a clean result. See tests/lib/text.sh and #398."
        bad=1
        ;;
    esac
  fi

  # 5. No /ActualText.
  example_actualtext "$out/$base.pdf" || bad=1

  # 6. A second build, into a directory of its own, is byte-identical.
  if ! runner_latexmk "$again/$base.stdout" \
       -usepretex="$pretex" -output-directory="$again" "$tex"; then
    echo "  SECOND BUILD FAILED (see $again/$base.log)"
    bad=1
  else
    example_identical "$out/$base.pdf" "$again/$base.pdf" || bad=1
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
