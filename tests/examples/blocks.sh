#!/usr/bin/env bash
# blocks.sh — delete each marked block of each template under templates/ and
# check that the class does what the block's comment says (#280).
#
# WHAT THIS IS
#
# Every block of a template carries one comment, `% Required:' or
# `% Optional:', stating what the class does when the block is deleted. Those
# comments are claims about the classes, and a class change can make one false
# without touching the template. This runner turns each comment into a run:
#
#   - the template itself, copied alone into an empty directory, builds clean
#     (the property `Optional' rests on, and #280's "builds when copied
#     alone");
#   - with an `Optional:' block deleted, the copy still builds clean: no
#     warning or overfull box outside tests/lib/log-allow.sh, and no
#     stray separator in the extracted text;
#   - with a `Required:' block deleted, the build stops, and the log carries
#     the error the comment quotes, so the comment and the class's message
#     cannot drift apart.
#
# "Clean" and "stray separator" are properties: no reference rendering of a
# template exists, and none is taken. A stray separator is a `|' that opens or
# closes a line or follows another `|', or a `,', `;', `:', or `.' that opens
# a line or is doubled; a line that ends in `:' is a label left without its
# value. The expected error texts come from the classes' own messages, which
# the manual documents ("Required-field validation", "Required fields and
# displayed contacts").
#
# WHICH LINES A COMMENT COVERS
#
# The templates' own header states the rule this runner applies: a comment at
# the left margin covers the lines below it up to the next blank line, and an
# indented comment covers the next line that is not itself a comment. The
# comment lines are deleted with the block.
#
# Every build runs from a copy in its own empty directory, with TEXINPUTS
# pointing at the repository root, as a user's copy finds an installed class.
# Run from anywhere. `make example-test' runs it after tests/examples/run.sh;
# `tests/examples/blocks.sh resume' checks only templates/resume.tex.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
out="$root/build/template-blocks"

# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
# shellcheck source=tests/lib/log-allow.sh
. "$root/tests/lib/log-allow.sh"
# shellcheck source=tests/lib/control.sh
. "$root/tests/lib/control.sh"

cd "$root" || exit 1

if [ ! -d templates ]; then
  echo "No templates/ directory, so there is nothing to check."
  exit 0
fi

# An optional argument keeps only the templates whose path contains it.
pattern="${1:-}"
templates=()
while IFS= read -r f; do
  case "$f" in
    *"$pattern"*) [ -n "$f" ] && templates+=("$f") ;;
  esac
done <<EOF
$(find templates -name '*.tex' | LC_ALL=C sort)
EOF

if [ "${#templates[@]}" -eq 0 ]; then
  echo "FAIL: no .tex file under templates/ matches '$pattern', so nothing was checked."
  exit 1
fi

if ! command -v pdftotext > /dev/null 2>&1; then
  echo "pdftotext (Poppler) is required: the separator check reads each PDF's text."
  exit 1
fi

rm -rf "$out"
mkdir -p "$out" || exit 1

# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
fanout_warm_fonts "$root/build/glyph-guard/template-blocks" || exit 1

# TeX breaks log lines at max_print_line, 79 by default, which would split a
# quoted message; l3msg also wraps its messages, prefixing each continuation
# with the module name in parentheses. The first is turned off here, and
# flat_log undoes the second.
export max_print_line=10000
export TEXINPUTS="$root:"

# blocks <file>: one line per marked block, `<kind> <first> <last> <message>',
# where kind is Required or Optional, first and last are the block's line
# numbers, comment included, and message is the text between the first pair
# of double quotes in a Required comment.
blocks() {
  awk '
    { line[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        if (line[i] !~ /^[ \t]*% (Required|Optional):/) continue
        kind = (line[i] ~ /% Required:/) ? "Required" : "Optional"
        last = i
        if (line[i] ~ /^%/) {
          # At the left margin: up to the next blank line.
          while (last < NR && line[last + 1] !~ /^[ \t]*$/) last++
        } else {
          # Indented: the next line that is not a comment.
          last = i + 1
          while (last <= NR && line[last] ~ /^[ \t]*%/) last++
          if (last > NR) { print "Unbounded", i, i, ""; continue }
        }
        msg = ""
        if (kind == "Required") {
          s = line[i]
          if (match(s, /"[^"]*"/)) msg = substr(s, RSTART + 1, RLENGTH - 2)
        }
        print kind, i, last, msg
      }
    }
  ' "$1"
}

# flat_log <log>: the log as one line, with l3msg's continuation prefixes
# removed and every run of white space made one space.
flat_log() {
  tr '\n' ' ' < "$1" | sed -E 's/\([a-z0-9-]+\)[[:space:]]+/ /g; s/[[:space:]]+/ /g'
}

# stray <text>: print each line of a PDF's extracted text that holds a stray
# separator. Returns 0 when there is one, 1 when there is none, and 2 when there
# was no text to look in.
stray() {
  local text="$1" rc
  text_is_unavailable "$text" && return 2
  case "$text" in
    *[![:space:]]*) ;;
    *) return 2 ;;
  esac
  text="$(sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' <<< "$text")" || return 2
  grep -nE '^\||\|$|\|[[:space:]]*\||^[,;:.]|[,;:][[:space:]]*[,;:.]|\.[[:space:]]*[,;:]|\.[[:space:]]+\.|:$' <<< "$text"
  rc=$?
  [ "$rc" -le 1 ] || rc=2
  return "$rc"
}

# stray_free <text>: stray, answering 0 only for a text without one.
stray_free() {
  stray "$1"
  [ "$?" -eq 1 ]
}

# The controls: one line for each shape of stray separator, which only that
# branch of the pattern in stray matches.
stray_controls() {
  local line
  echo "== controls =="
  control "separators between present fields" OK \
    stray_free 'ada@example.com | +1 416 555 0142 | Toronto, Ontario'
  while IFS= read -r line; do
    control "a stray separator in '$line'" "$line" stray_free "$line"
  done <<'LINES'
| ada@example.com
ada@example.com |
ada@example.com | | Toronto
, Ontario
Toronto,, Ontario
Example Inc., Ontario
First point. . Second point
ORCID:
LINES
  echo
}

# check_clean <dir> <base>: build <dir>/<base>.tex and assert it builds
# clean with no stray separator. Prints what failed; returns 1 on a failure.
check_clean() {
  local dir="$1" base="$2" unexpected bad
  if ! (cd "$dir" && runner_latexmk "$dir/$base.stdout" "$base.tex"); then
    echo "    BUILD FAILED (see $dir/$base.log)"
    return 1
  fi
  if [ ! -s "$dir/$base.pdf" ]; then
    echo "    BUILD LEFT NO PDF in $dir"
    return 1
  fi
  unexpected="$(runner_log_scan "$dir/$base.log" "$LOG_ALLOW")"
  case "$?" in
    1) ;;
    0)
      echo "    UNEXPECTED LOG LINES:"
      printf '%s\n' "$unexpected" | sed 's/^/      /'
      return 1
      ;;
    *) echo "    UNREADABLE LOG: $dir/$base.log was not scanned"; return 1 ;;
  esac
  bad="$(stray "$(text_extract "$dir/$base.pdf")")"
  case "$?" in
    1) return 0 ;;
    0)
      echo "    STRAY SEPARATOR in the extracted text:"
      printf '%s\n' "$bad" | sed 's/^/      /'
      ;;
    *) echo "    NO EXTRACTED TEXT: $dir/$base.pdf was not checked for separators" ;;
  esac
  return 1
}

# check_error <dir> <base> <message>: build once and assert the build stops
# with <message> in the log.
check_error() {
  local dir="$1" base="$2" msg="$3"
  if [ -z "$msg" ]; then
    echo "    THE COMMENT QUOTES NO ERROR: nothing to check the build against"
    return 1
  fi
  if (cd "$dir" && lualatex -interaction=nonstopmode -halt-on-error \
        "$base.tex") > "$dir/$base.stdout" 2>&1; then
    echo "    BUILT WITHOUT AN ERROR, but the comment says the build stops"
    return 1
  fi
  if ! flat_log "$dir/$base.log" | grep -qF "Error: $msg"; then
    echo "    STOPPED, BUT NOT WITH \"$msg\":"
    grep -m 3 '^!' "$dir/$base.log" | sed 's/^/      /'
    return 1
  fi
  return 0
}

fail=0
total=0
why=""
stray_controls
[ "$controls_failed" -eq 0 ] || fail=1

for tex in "${templates[@]}"; do
  base="$(basename "$tex" .tex)"
  echo "== $tex =="

  # The template itself, copied alone.
  dir="$out/$base/whole"
  mkdir -p "$dir" && cp "$tex" "$dir/"
  total=$((total + 1))
  if why="$(check_clean "$dir" "$base")"; then
    echo "  whole, copied alone: builds clean, no stray separator"
  else
    echo "  whole, copied alone: FAILED"
    printf '%s\n' "$why"
    fail=1
  fi

  list="$(blocks "$tex")"
  if [ -z "$list" ]; then
    echo "  FAIL: no Required: or Optional: comment found, so no block was checked"
    fail=1
    continue
  fi

  n=0
  while IFS=' ' read -r kind first last msg; do
    n=$((n + 1))
    total=$((total + 1))
    label="$kind, lines $first-$last"
    if [ "$kind" = Unbounded ]; then
      echo "  line $first: FAILED: an indented comment with no line of code below it"
      fail=1
      continue
    fi
    dir="$out/$base/$n"
    mkdir -p "$dir"
    sed "${first},${last}d" "$tex" > "$dir/$base.tex"
    if [ "$kind" = Required ]; then
      if why="$(check_error "$dir" "$base" "$msg")"; then
        echo "  $label: deleted, stops with \"$msg\""
      else
        echo "  $label: FAILED"
        printf '%s\n' "$why"
        fail=1
      fi
    else
      if why="$(check_clean "$dir" "$base")"; then
        echo "  $label: deleted, builds clean, no stray separator"
      else
        echo "  $label: FAILED"
        printf '%s\n' "$why"
        fail=1
      fi
    fi
  done <<EOF
$list
EOF
done

echo
if [ "$fail" -eq 0 ]; then
  echo "ALL $total TEMPLATE BUILDS PASSED (${#templates[@]} templates)"
else
  echo "TEMPLATE BLOCK CHECKS FAILED"
fi
exit "$fail"
