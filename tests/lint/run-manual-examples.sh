#!/usr/bin/env bash
# run-manual-examples.sh — the manual's complete examples are compiled (#458)
#
# `doc/careerdossier.tex`, "Complete examples", publishes complete documents for
# a reader to copy. Each must be the text of a fixture that the smoke suite
# compiles. This asserts that the chapter's complete documents and the bodies of
# `tests/smoke/manual-example-*.tex` are in bijection:
#
#   1. every complete document in the chapter equals exactly one fixture body;
#   2. every fixture body equals exactly one complete document;
#   3. the two sets therefore have the same size.
#
# A block counts as a complete document when it declares a class and opens a
# document environment; a fragment that illustrates one command is out of scope.
# Matching is by exact text, not by name or order, so renaming a fixture or
# reordering the chapter breaks nothing.
#
# Requirements: bash, awk, and cmp. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

# Output guards that answer "could not check" apart from "absent".
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"

manual="$root/doc/careerdossier.tex"
smoke="$root/tests/smoke"
work="$root/build/manual-examples"
fail=0

# ---------------------------------------------------------------------------
# One awk program: every complete-document block in the chapter, one file each,
# plus the count on stdout.
# ---------------------------------------------------------------------------
extract_blocks() {
  awk -v outdir="$2" '
    /^\\section\{Complete examples\}/ { inchapter = 1; next }
    inchapter && /^\\section\{/       { inchapter = 0 }
    !inchapter                        { next }
    /^\\begin\{latexcode\}$/          { inblock = 1; buf = ""; next }
    inblock && /^\\end\{latexcode\}$/ {
        inblock = 0
        if (buf ~ /documentclass/ && buf ~ /begin\{document\}/) {
          n++; f = outdir "/block-" n ".tex"; printf "%s", buf > f; close(f)
        }
        next
      }
    inblock                           { buf = buf $0 "\n" }
    END                               { print n+0 }
  ' "$1"
}

# A fixture's body is everything from its first \documentclass on.
fixture_body() {
  awk '/^\\documentclass/ { p = 1 } p' "$1"
}

check_tree() {
  local manual_file="$1" smoke_dir="$2" label="$3"
  local blocks fixtures n_blocks n_fixtures fixture body matched bad=0

  blocks="$work/$label"
  rm -rf "$blocks"
  mkdir -p "$blocks" || {
    echo "  CANNOT CREATE $blocks — nothing was compared, so this is not"
    echo "    evidence that the manual and its fixtures agree"
    return 1
  }

  n_blocks="$(extract_blocks "$manual_file" "$blocks")"

  fixtures=()
  for fixture in "$smoke_dir"/manual-example-*.tex; do
    [ -e "$fixture" ] || continue
    fixtures+=("$fixture")
  done
  n_fixtures="${#fixtures[@]}"

  # Zero blocks is a failure: a chapter this cannot find an example in looks like
  # one that publishes none.
  if [ "$n_blocks" -eq 0 ]; then
    echo "  NO COMPLETE DOCUMENT FOUND in \"Complete examples\";"
    echo "    the shape this reads has changed, so nothing was compared"
    return 1
  fi

  if [ "$n_blocks" != "$n_fixtures" ]; then
    echo "  SET MISMATCH: the chapter publishes $n_blocks complete documents,"
    echo "    and tests/smoke/ holds $n_fixtures manual-example-*.tex fixtures"
    bad=1
  fi

  for fixture in ${fixtures[@]+"${fixtures[@]}"}; do
    body="$blocks/$(basename "$fixture" .tex).body"
    fixture_body "$fixture" > "$body"
    matched=0
    for b in "$blocks"/block-*.tex; do
      [ -e "$b" ] || continue
      if cmp -s "$body" "$b"; then
        matched=$(( matched + 1 ))
        mv "$b" "$b.claimed"
      fi
    done
    if [ "$matched" -ne 1 ]; then
      echo "  DRIFTED: $(basename "$fixture") matches $matched published examples, expected 1"
      bad=1
    fi
  done

  # Anything still unclaimed is a published example no fixture holds. The count
  # check above usually catches this first; this names which.
  for b in "$blocks"/block-*.tex; do
    [ -e "$b" ] || continue
    echo "  UNCOVERED: a published example that no fixture holds, opening:"
    echo "    $(head -1 "$b")"
    bad=1
  done

  [ "$bad" -eq 0 ] && echo "  $n_blocks published examples, $n_fixtures fixtures, in bijection"
  return "$bad"
}

echo "== every complete example the manual publishes is compiled =="
check_tree "$manual" "$smoke" tree || fail=1
echo

# ---------------------------------------------------------------------------
# Controls. Each pairs a manual with a fixture directory and states the verdict
# it must produce.
# ---------------------------------------------------------------------------
echo "== fixtures (the lint's own failure modes) =="
fx="$root/build/manual-examples-selftest"
rm -rf "$fx"
mkdir -p "$fx" || { echo "cannot create $fx" >&2; exit 2; }

# A minimal manual carrying two complete documents and one fragment, which must
# not be counted as a complete document.
make_manual() {
  cat > "$1" <<'MANUAL'
\section{Complete examples}

\subsection{One}

\begin{latexcode}
\documentclass{careerdossier-resume}
\begin{document}
One.
\end{document}
\end{latexcode}

A fragment, which is not a complete document and must not be counted:

\begin{latexcode}
\CDossierSection{Experience}
\end{latexcode}

\subsection{Two}

\begin{latexcode}
\documentclass{careerdossier-cv}
\begin{document}
Two.
\end{document}
\end{latexcode}

\section{Further reading}
MANUAL
}

make_fixture() {
  printf '%% header comment\n%s' "$2" > "$1"
}

# expect <pass|fail> <label> <manual> <fixture dir> <text>...: the verdict, and
# each text the report must hold.
expect() {
  local want="$1" label="$2" manual_file="$3" smoke_dir="$4" got text
  shift 4
  if check_tree "$manual_file" "$smoke_dir" "selftest-$label" > "$fx/$label.out" 2>&1
  then got=pass; else got=fail; fi
  for text in "$@"; do
    text_contains "$(cat "$fx/$label.out")" "$text" || got="$got without '$text'"
  done
  if [ "$got" = "$want" ]; then
    printf '  %-28s %s as intended\n' "$label" "$got"
  else
    printf '  %-28s EXPECTED %s, GOT %s\n' "$label" "$want" "$got"
    sed 's/^/      /' "$fx/$label.out"
    fail=1
  fi
}

one=$'\\documentclass{careerdossier-resume}\n\\begin{document}\nOne.\n\\end{document}\n'
two=$'\\documentclass{careerdossier-cv}\n\\begin{document}\nTwo.\n\\end{document}\n'

# 1. Both examples held, exactly: passes, and the fragment is not counted.
mkdir -p "$fx/ok"; make_manual "$fx/manual.tex"
make_fixture "$fx/ok/manual-example-one.tex" "$one"
make_fixture "$fx/ok/manual-example-two.tex" "$two"
expect pass complete-set "$fx/manual.tex" "$fx/ok" "2 published examples, 2 fixtures"

# 2. An example published with no fixture.
mkdir -p "$fx/missing"
make_fixture "$fx/missing/manual-example-one.tex" "$one"
expect fail example-without-fixture "$fx/manual.tex" "$fx/missing" \
  "SET MISMATCH" "UNCOVERED"

# 3. A fixture holding text the manual no longer publishes.
mkdir -p "$fx/stale"
make_fixture "$fx/stale/manual-example-one.tex" "$one"
make_fixture "$fx/stale/manual-example-two.tex" "$two"
make_fixture "$fx/stale/manual-example-gone.tex" \
  $'\\documentclass{careerdossier-letter}\n\\begin{document}\nGone.\n\\end{document}\n'
expect fail fixture-without-example "$fx/manual.tex" "$fx/stale" \
  "SET MISMATCH" "DRIFTED: manual-example-gone.tex matches 0"

# 4. One published example edited without its fixture: plain drift.
mkdir -p "$fx/drift"
make_fixture "$fx/drift/manual-example-one.tex" \
  $'\\documentclass{careerdossier-resume}\n\\begin{document}\nEdited.\n\\end{document}\n'
make_fixture "$fx/drift/manual-example-two.tex" "$two"
expect fail drifted-text "$fx/manual.tex" "$fx/drift" \
  "DRIFTED: manual-example-one.tex matches 0" "UNCOVERED"

# 5. A manual whose chapter this cannot find: must fail, never pass over an
#    empty set.
sed 's/^\\section{Complete examples}$/\\section{Worked examples}/' \
  "$fx/manual.tex" > "$fx/manual-renamed.tex"
expect fail chapter-not-found "$fx/manual-renamed.tex" "$fx/ok" \
  "NO COMPLETE DOCUMENT FOUND"

echo
if [ "$fail" -ne 0 ]; then
  echo "MANUAL EXAMPLE COVERAGE FAILED"
  exit 1
fi
echo "MANUAL EXAMPLE COVERAGE HELD"
