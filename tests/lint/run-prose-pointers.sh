#!/usr/bin/env bash
# run-prose-pointers.sh — every prose section pointer resolves (#559)
#
# The documentation cites a heading in another file in prose, in the two forms
# `CONTRIBUTING.md`, "Documentation heading convention", sets:
#
#   `PATH.md`, "Section Name"          (several names joined by "and" or commas)
#   "Section Name" in `PATH.md`
#
# For every such citation in a tracked Markdown file, with or without backticks
# and outside fenced code, this asserts:
#
#   1. PATH.md exists, resolved against the repository root, then against the
#      citing file's own directory: a skill cites its own `reference.md` by bare
#      name;
#   2. every quoted name is a heading in PATH.md;
#   3. the citation takes one of those two forms. A backticked path followed by
#      a parenthetical ("Name"), by section "Name", or by a bare "Name" is
#      resolved too, and then fails with the form to write instead, except in
#      CHANGELOG.md, whose shipped entries stay as written.
#
# One citation can carry several names, so the count reported is of names
# resolved, not of citations found.
#
# Citations wrap across lines, so each file is flattened to one line before
# matching, with a line index kept so that a failure names its line.
#
# The path is matched with one simple regex and the rest of the citation is
# delimited with index() and substr(). A single regex for the whole citation is
# not portable: the one-true-awk matches a negated class past the character it
# excludes.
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
# One awk program. It buffers each file, flattens it, scans for citations, and
# loads the headings of each target on demand with getline.
#
# Emits `UNRESOLVED <file>:<line> <pointer> <why>` per failure, `CHECKED <n>`
# (resolutions) and `POINTERS <n>` once. Exit 1 if anything was unresolved.

read -r -d '' awk_check <<'AWK'
function load_headings(path,   line, h, seen, infence) {
  if (path in loaded) return loaded[path]
  loaded[path] = 0
  while ((getline line < path) > 0) {
    # A comment in a fenced example starts with `#' and is not a heading.
    if (line ~ /^ *(```|~~~)/) infence = !infence
    else if (!infence && line ~ /^#+ /) {
      h = line
      sub(/^#+ +/, "", h)
      sub(/ +$/, "", h)
      have[path SUBSEP h] = 1
      loaded[path] = 1
    }
  }
  close(path)
  return loaded[path]
}

# Resolve a cited path: repository root first, then the citing file's directory.
function resolve(citing, target,   dir, cand) {
  cand = root "/" target
  if (isfile(cand)) return cand
  dir = citing
  sub(/\/[^\/]*$/, "", dir)
  cand = dir "/" target
  if (isfile(cand)) return cand
  return ""
}

function isfile(p,   line, rc) {
  if (p in filecache) return filecache[p]
  rc = ((getline line < p) >= 0)
  close(p)
  filecache[p] = rc
  return rc
}

function lineof(off,   i) {
  for (i = nlines; i >= 1; i--)
    if (start[i] <= off) return lineno[i]
  return 1
}

function flush_file(   rest, base, path, names, n, i, tgt, nm, ms, ml,
                     after, trimmed, before, bt, cp, form, oldok) {
  if (curfile == "") return
  rest = buf
  base = 0
  # CHANGELOG.md keeps its shipped citations as written: their headings are
  # still resolved, but their form is not checked.
  oldok = (curfile ~ /(^|\/)CHANGELOG\.md$/)
  # One simple regex for the path, then index() and substr() for everything
  # else. The header says why.
  while (match(rest, /[A-Za-z0-9_.\/-]+\.md/)) {
    ms = RSTART
    ml = RLENGTH
    path = substr(rest, ms, ml)
    bt = (ms > 1 && substr(rest, ms - 1, 1) == "`" && substr(rest, ms + ml, 1) == "`")
    after = substr(rest, ms + ml + bt)
    before = substr(rest, 1, ms - 1 - bt)
    trimmed = after
    sub(/^ +/, "", trimmed)
    n = 0
    form = ""
    if (substr(after, 1, 3) == ", \"") {
      form = "template"
      n = names_from(substr(after, 3), names)
    } else if (length(before) >= 5 && substr(before, length(before) - 4) == "\" in ") {
      form = "template"
      n = name_before(substr(before, 1, length(before) - 4), names)
    } else if (bt && substr(trimmed, 1, 1) == "(") {
      cp = index(trimmed, ")")
      if (cp > 0) { form = "parenthetical"; n = split_quoted(substr(trimmed, 2, cp - 2), names) }
    } else if (bt && substr(trimmed, 1, 9) == "section \"") {
      form = "section"
      n = names_from(substr(trimmed, 9), names)
    } else if (bt && substr(trimmed, 1, 1) == "\"") {
      form = "bare-quoted"
      n = names_from(trimmed, names)
    }
    if (n == 0) { base += ms + ml - 1; rest = substr(rest, ms + ml); continue }

    pointers++
    if (form != "template" && !oldok) {
      printf "UNRESOLVED\t%s:%d\t%s\twrite this %s citation as `%s`, \"%s\"\n",
             curfile, lineof(base + ms), path, form, path, names[1]
      bad = 1
    }
    tgt = resolve(curfile, path)
    if (tgt == "") {
      printf "UNRESOLVED\t%s:%d\t%s\tno such file, from the root or from %s/\n",
             curfile, lineof(base + ms), path, dirof(curfile)
      bad = 1
    } else if (!load_headings(tgt)) {
      printf "UNRESOLVED\t%s:%d\t%s\ttarget has no headings at all\n",
             curfile, lineof(base + ms), path
      bad = 1
    }
    for (i = 1; i <= n; i++) {
      nm = names[i]
      checked++
      if (tgt != "" && !((tgt SUBSEP nm) in have)) {
        printf "UNRESOLVED\t%s:%d\t%s (\"%s\")\tno heading of that name in %s\n",
               curfile, lineof(base + ms), path, nm, path
        bad = 1
      }
    }
    base += ms + ml - 1
    rest = substr(rest, ms + ml)
  }
  curfile = ""
  buf = ""
  nlines = 0
}

function dirof(p,   d) { d = p; sub(/\/[^\/]*$/, "", d); return d }

# The names that follow a template-form path: "A", then any further names
# joined by " and ", ", and ", or ", ". Starts at the first quote.
function names_from(s, out,   n, b, q) {
  n = 0
  while (substr(s, 1, 1) == "\"") {
    b = index(substr(s, 2), "\"")
    if (b == 0) break
    q = substr(s, 2, b - 1)
    if (q == "") break
    out[++n] = q
    s = substr(s, b + 2)
    if (substr(s, 1, 6) == " and \"") s = substr(s, 6)
    else if (substr(s, 1, 7) == ", and \"") s = substr(s, 7)
    else if (substr(s, 1, 3) == ", \"") s = substr(s, 3)
    else break
  }
  return n
}

# The one name of a "Name" in PATH.md citation: the quoted text that ends s.
function name_before(s, out,   e, i) {
  e = length(s)
  if (substr(s, e, 1) != "\"") return 0
  for (i = e - 1; i >= 1; i--) if (substr(s, i, 1) == "\"") break
  if (i < 1 || e - i - 1 < 1) return 0
  out[1] = substr(s, i + 1, e - i - 1)
  return 1
}

# The quoted names in a parenthetical, by hand rather than by regex. The path is
# backtick-delimited and is not passed in, so it cannot be read as a name.
function split_quoted(paren, out,   n, i, a, b, q) {
  n = 0
  i = 1
  while (1) {
    a = index(substr(paren, i), "\"")
    if (a == 0) break
    a = i + a - 1
    b = index(substr(paren, a + 1), "\"")
    if (b == 0) break
    b = a + b
    q = substr(paren, a + 1, b - a - 1)
    if (q != "") out[++n] = q
    i = b + 1
  }
  return n
}

BEGIN { FS = "\n"; curfile = ""; buf = ""; nlines = 0; fence = 0 }

FILENAME != curfile { flush_file(); curfile = FILENAME; fence = 0 }

{
  line = $0
  # Fenced code is illustration, not a pointer. Blank the line but keep it, so
  # the line index stays aligned with the source.
  if (line ~ /^ *(```|~~~)/) { fence = !fence; line = "" }
  else if (fence) line = ""
  # Trim before joining. A name split across the wrap must flatten to one space
  # between its words, or it is absent from the target under a string compare.
  sub(/^[ \t]+/, "", line)
  sub(/[ \t]+$/, "", line)
  nlines++
  lineno[nlines] = FNR
  start[nlines] = length(buf) + 1
  buf = buf line " "
}

END {
  flush_file()
  printf "POINTERS\t%d\n", pointers
  printf "CHECKED\t%d\n", checked
  exit bad ? 1 : 0
}
AWK

# check_files <file>... — one line per unresolved pointer; returns 1 if any.
check_files() {
  awk -v root="$root" "$awk_check" "$@"
}

# ---------------------------------------------------------------------------
# The tree.

echo "== every prose section pointer in the tree resolves =="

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
  pointers="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "POINTERS" { print $2 }')"
  checked="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "CHECKED" { print $2 }')"
  if [ "${pointers:-0}" -eq 0 ]; then
    echo "  FAIL: ${#tracked[@]} Markdown files contain no prose section pointers"
    echo "        at all. The tree has dozens, so the parse has broken rather"
    echo "        than the tree having changed."
    fail=1
  fi
  if [ "$rc" -ne 0 ]; then
    printf '%s\n' "$out" | awk -F'\t' '$1 == "UNRESOLVED" {
      printf "  FAIL: %s points at %s\n        -> %s\n", $2, $3, $4 }'
    fail=1
  fi
  [ "${pointers:-0}" -gt 0 ] &&
    echo "  $checked resolutions across $pointers pointers in ${#tracked[@]} files"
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

self_check pointerfixture-resolvable.md   "OK" 1
self_check pointerfixture-bad-file.md     "no such file"
self_check pointerfixture-bad-heading.md  "no heading of that name"
self_check pointerfixture-wrapped.md      "OK" 2
self_check pointerfixture-sibling.md      "OK" 1
self_check pointerfixture-fenced.md       "OK" 1
self_check pointerfixture-fenced-heading.md "no heading of that name"
self_check pointerfixture-second-name.md  "no heading of that name"
self_check pointerfixture-in-form.md      "OK" 3
self_check pointerfixture-in-bad-heading.md "no heading of that name"
self_check pointerfixture-old-parenthetical.md "write this parenthetical citation as"
self_check pointerfixture-old-section.md  "write this section citation as"
self_check pointerfixture-old-bare-quoted.md "write this bare-quoted citation as"

echo
if [ "$fail" -eq 0 ]; then
  echo "PROSE POINTER LINT PASSED"
else
  echo "PROSE POINTER LINT FAILED"
fi
exit "$fail"
