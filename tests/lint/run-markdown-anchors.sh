#!/usr/bin/env bash
# run-markdown-anchors.sh — every Markdown anchor link resolves (#407)
#
# For every `](TARGET.md#anchor)` and every same-file `](#anchor)` in a tracked
# Markdown file, outside fenced code and inline code, this asserts:
#
#   1. TARGET.md exists, resolved relative to the linking file's directory;
#   2. `anchor` is the anchor of some heading in TARGET.md.
#
# GitHub derives an anchor by lowercasing the heading, dropping everything that
# is not a letter, digit, space, hyphen, or underscore, and turning each space
# into a hyphen. The derivation here removes ASCII punctuation by name, plus the
# two non-ASCII marks the headings in this repository use, the em dash and the
# rightwards arrow, and keeps every other byte, so accented letters survive. A
# heading that uses other punctuation is reported as missing: the fix is to
# teach the derivation, not to delete the check.
#
# Duplicate headings are not detected. GitHub appends `-1`, `-2` to the anchors
# of repeats, and this lint would report a link to one as unresolved.
#
# Requirements: bash, awk, and git (for the tracked-file list). Run from
# anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fixtures="$here/fixtures"
fail=0

# Output guards that answer "could not check" apart from "absent".
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"

# ---------------------------------------------------------------------------
# One awk program: it scans the files it is given for links, and loads each link
# target's anchors on demand with getline.
#
# Emits `UNRESOLVED <file>:<line> <link> <why>` per failure and `CHECKED <n>`
# once. Exit 1 if any link was unresolved.

read -r -d '' awk_check <<'AWK'
function anchor(h,   s) {
  s = tolower(h)
  # Non-ASCII punctuation these headings actually use. Removed before the ASCII
  # pass because a byte-wise class cannot name them.
  gsub(/—/, "", s)
  gsub(/→/, "", s)
  # ASCII punctuation, by name: a whitelist would drop accented letters.
  gsub(/[][!"#$%&'"'"'()*+,.\/:;<=>?@^`{|}~\\]/, "", s)
  sub(/^ +/, "", s); sub(/ +$/, "", s)
  # One hyphen per space, not per run of spaces. Removing a dash or an arrow
  # leaves the spaces that flanked it, and GitHub turns both into hyphens:
  # `XeLaTeX → LuaLaTeX` is `xelatex--lualatex`.
  gsub(/ /, "-", s)
  return s
}

# Load the anchors of one target file. Sets loaded[path] to 1 if it was readable
# and -1 if it was not, so a missing file is told apart from one with no
# headings.
function load(path,   line, h, fence, n) {
  if (path in loaded) return loaded[path]
  fence = 0; n = 0
  while ((getline line < path) > 0) {
    n++
    if (line ~ /^[ \t]*(```|~~~)/) { fence = !fence; continue }
    if (fence) continue
    if (line ~ /^#{1,6} /) {
      h = line
      sub(/^#+ +/, "", h)
      sub(/ +$/, "", h)
      have[path SUBSEP anchor(h)] = 1
    }
  }
  close(path)
  loaded[path] = (n > 0) ? 1 : -1
  return loaded[path]
}

function resolve(file, target,   dir, path) {
  if (target == "") return file
  dir = file
  if (sub(/\/[^\/]*$/, "", dir) == 0) dir = "."
  path = dir "/" target
  while (sub(/[^\/]+\/\.\.\//, "", path)) { }
  sub(/^\.\//, "", path)
  return path
}

FNR == 1 { fence = 0 }
/^[ \t]*(```|~~~)/ { fence = !fence; next }
fence { next }
{
  rest = $0
  # Inline code spans are examples, not links. Link text may contain a span;
  # deleting it leaves the `](target)` half, which is all that is matched below.
  gsub(/`[^`]*`/, " ", rest)
  while (match(rest, /\]\([^()#]*#[^()]+\)/)) {
    seg = substr(rest, RSTART + 2, RLENGTH - 3)   # strip "](" and ")"
    rest = substr(rest, RSTART + RLENGTH)
    hash = index(seg, "#")
    target = substr(seg, 1, hash - 1)
    frag = substr(seg, hash + 1)
    # External links are not ours to resolve, and `make links` owns URLs.
    if (target ~ /:\/\//) continue
    # Only Markdown targets; the empty target is the same-file form.
    if (target != "" && target !~ /\.md$/) continue
    if (frag == "") continue

    checked++
    path = resolve(FILENAME, target)
    if (load(path) < 0) {
      printf "UNRESOLVED\t%s:%d\t%s#%s\tno such file, or it is empty: %s\n",
             FILENAME, FNR, target, frag, path
      bad = 1
      continue
    }
    if (!((path SUBSEP frag) in have)) {
      printf "UNRESOLVED\t%s:%d\t%s#%s\tno heading in %s derives that anchor\n",
             FILENAME, FNR, target, frag, path
      bad = 1
    }
  }
}
END {
  # Report how much was inspected, so that "nothing matched" cannot read as a
  # pass.
  printf "CHECKED\t%d\n", checked
  exit bad ? 1 : 0
}
AWK

# check_files <file>... — one line per unresolved link; returns 1 if any.
check_files() {
  awk "$awk_check" "$@"
}

# ---------------------------------------------------------------------------
# The tree.

echo "== every Markdown anchor link in the tree resolves =="

# --others adds the untracked files, so a new file is checked before `git add`;
# without --cached the list would hold only those.
tracked=()
while IFS= read -r f; do
  case "$f" in
    tests/lint/fixtures/*) continue ;;   # deliberately broken; see below
  esac
  [ -f "$root/$f" ] && tracked+=("$root/$f")
done <<EOF
$(cd "$root" && git ls-files --cached --others --exclude-standard '*.md')
EOF

if [ "${#tracked[@]}" -eq 0 ]; then
  echo "  FAIL: no Markdown files found. Either this is not a checkout"
  echo "        or the file list broke; the lint would otherwise assert nothing."
  fail=1
else
  out="$(cd "$root" && check_files "${tracked[@]}")"
  rc=$?
  checked="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "CHECKED" { print $2 }')"
  if [ "${checked:-0}" -eq 0 ]; then
    echo "  FAIL: ${#tracked[@]} Markdown files contain no anchor links at all,"
    echo "        so the link parse has broken and nothing was checked."
    fail=1
  fi
  if [ "$rc" -ne 0 ]; then
    printf '%s\n' "$out" | awk -F'\t' '$1 == "UNRESOLVED" {
      printf "  FAIL: %s links to %s\n        -> %s\n", $2, $3, $4 }'
    fail=1
  fi
  [ "${checked:-0}" -gt 0 ] &&
    echo "  $checked anchor links checked across ${#tracked[@]} files"
fi

# ---------------------------------------------------------------------------
# Fixtures. Each pins one verdict, so a lint that stopped detecting anything
# fails here rather than passing everything.

echo
echo "== fixtures (the lint's own failure modes) =="
# self_check <fixture> <expected verdict> [<links checked>] -- an OK also gives
# the count, so a scan that stopped early cannot pass as a clean one.
self_check() {
  local fixture="$1" expected="$2" want="${3:-}" out rc got
  out="$(cd "$fixtures" && check_files "$fixtures/$fixture")"
  rc=$?
  if [ "$expected" = "OK" ]; then
    if [ "$rc" -ne 0 ]; then
      echo "  $fixture EXPECTED PASS but the lint reported:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
      return
    fi
    got="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "CHECKED" { print $2 }')"
    if [ "$got" != "$want" ]; then
      echo "  $fixture CHECKED ${got:-nothing}, expected $want"
      fail=1
    else
      echo "  $fixture accepted as intended ($got checked)"
    fi
    return
  fi
  if [ "$rc" -eq 0 ]; then
    echo "  $fixture EXPECTED FAILURE but the lint passed it"
    fail=1
    return
  fi
  # A check that could not run is not a report about the lint's message.
  text_contains "$out" "$expected"
  case "$?" in
    0) echo "  $fixture rejected as intended ($expected)" ;;
    1)
      echo "  $fixture FAILED for the wrong reason: expected '$expected', got:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
      ;;
    *)
      echo "  $fixture PRODUCED NO CHECKABLE OUTPUT: '$expected' was never"
      echo "    looked for, so the rejection has not been shown to be the"
      echo "    intended one."
      fail=1
      ;;
  esac
}

self_check anchorfixture-resolvable.md   "OK" 4
self_check anchorfixture-bad-anchor.md   "no heading in"
self_check anchorfixture-bad-file.md     "no such file"
self_check anchorfixture-same-file.md    "OK" 1
self_check anchorfixture-fenced.md       "OK" 1
self_check anchorfixture-collapse.md     "OK" 2
self_check anchorfixture-inline-code.md  "OK" 1

echo
if [ "$fail" -eq 0 ]; then
  echo "MARKDOWN ANCHOR LINT PASSED"
else
  echo "MARKDOWN ANCHOR LINT FAILED"
fi
exit "$fail"
