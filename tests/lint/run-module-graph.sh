#!/usr/bin/env bash
# run-module-graph.sh — module edges match each file's declarations (#731)
#
# `docs/ARCHITECTURE.md', "Module graph and data flow", sets the direction the
# Work's files load each other in, and "Public and internal surfaces" says that
# a private name crossing a module boundary is declared by the file that owns
# it. This lint checks both against the code.
#
# THE DECLARATIONS
#
# Every Work file declares, in its header (any line before its \Provides...
# line), two lists, each on one or more lines:
#
#   %% Offers: <the private names of this module that other Work files use>
#   %% Reads: <the internals of other packages or the kernel this file reads>
#
# `none' stands for an empty list. A private name is one of the form
# \__cdossier_<module>_..., or the same with an l, g, or c prefix; its module
# is the word after `cdossier_'. An outside internal is any name containing
# `@' that does not contain `cdossier': \@auxout, \hyper@link@, a name built
# with \use:c { @abspage@last }, or the `Hy@' prefix a key name is joined to.
#
# WHAT IT ASSERTS
#
# Each verdict below is one line, `<VERDICT>: <file>: <name>':
#
#   NO DECLARATION       a Work file has no Offers or no Reads line in its
#                        header.
#   Rule 1, calls across modules:
#   UNDECLARED CALL      a file uses another module's private name that the
#                        owning file does not offer, or whose module has no
#                        file.
#   STALE OFFER          an offered name that its file does not define, or
#                        that no other file uses.
#   Rule 2, outside internals:
#   UNDECLARED INTERNAL  a file reads an outside internal it does not declare.
#   STALE READ           a declared internal the file does not read.
#   Rule 3, the \RequirePackage graph:
#   AGAINST DIRECTION    a file requires a CareerDossierTeX module whose rank,
#                        below, is not lower than its own, or a package calls
#                        \LoadClass.
#   FORBIDDEN EDGE       a Work file requires `biblatex' or
#                        `careerdossier-biblatex': BibLaTeX stays opt-in, and
#                        the CV never loads it (AGENTS.md, "Layout").
#
# Comments are stripped before the code is read, so a name in a comment is
# neither a use nor a definition. The scan is lexical: a name assembled from
# pieces at run time, other than through a literal \use:c argument, is not
# seen.
#
# THE RANKS
#
# From the module graph in `docs/ARCHITECTURE.md': base and tokens load no
# other module (0); typography, theme, links, and metadata load only those (1);
# components loads all of them (2); the four classes, and the optional
# BibLaTeX package a document loads beside a class, sit on top (3). A file may
# require only a module of lower rank. A module with no rank is reported as
# AGAINST DIRECTION, so a new Work file must be placed here first.
#
# THE CONTROLS
#
# Each tree under tests/lint/fixtures/modulegraph/ is a miniature Work whose
# files are named `lintfixture-<module>'. `ok/' must pass; every other tree
# must produce its verdict and only that verdict, the number of times its
# README gives. The same scan function reads the fixtures and the Work.
#
# Requirements: bash and a POSIX awk. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fixtures="$here/fixtures/modulegraph"
fail=0

# scan <file>... -- one verdict line per finding, file names as basenames.
scan() {
  awk '
    function strip(s,   i, c, out) {
      # Drop everything from the first `%` not escaped by a backslash.
      out = ""
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "%" && (i == 1 || substr(s, i - 1, 1) != "\\")) break
        out = out c
      }
      return out
    }
    function base(path,   b) {
      b = path; sub(/.*\//, "", b); return b
    }
    function module(path,   b) {
      b = base(path); sub(/\.[a-z]+$/, "", b); sub(/.*-/, "", b); return b
    }
    function namemod(n,   m) {
      m = n; sub(/^\\[lgc]?__cdossier_/, "", m); sub(/_.*/, "", m); return m
    }
    function stem(n) { sub(/:.*/, "", n); return n }
    BEGIN {
      rank["base"] = 0; rank["tokens"] = 0
      rank["typography"] = 1; rank["theme"] = 1
      rank["links"] = 1; rank["metadata"] = 1
      rank["components"] = 2
      rank["resume"] = 3; rank["letter"] = 3; rank["cv"] = 3
      rank["statement"] = 3; rank["biblatex"] = 3
    }
    FNR == 1 {
      nfiles++; file[nfiles] = FILENAME; inheader = 1
      owner[module(FILENAME)] = FILENAME
    }
    {
      f = FILENAME; line = $0
      if (inheader && line ~ /^\\Provides/) inheader = 0
      if (inheader && line ~ /^%% (Offers|Reads):/) {
        kind = (line ~ /^%% Offers:/) ? "offer" : "read"
        hasdecl[f, kind] = 1
        rest = line; sub(/^%% [A-Za-z]+:[ \t]*/, "", rest)
        nw = split(rest, w, /[ \t]+/)
        for (i = 1; i <= nw; i++) {
          if (w[i] == "" || w[i] == "none") continue
          t = w[i]; sub(/^\\/, "", t)
          if (kind == "offer") { offered[f, w[i]] = 1; offerlist[f] = offerlist[f] " " w[i] }
          else { declread[f, t] = 1; readlist[f] = readlist[f] " " t }
        }
      }
      code = strip(line)
      if (code == "") next
      # Private names.
      s = code
      while (match(s, /\\[lgc]?__cdossier_[a-z]+_[A-Za-z0-9_]*(:[A-Za-z]*)?/)) {
        n = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        defined[f, stem(n)] = 1
        if (namemod(n) != module(f)) {
          if (!((f, n) in crossed)) { crossed[f, n] = 1; ncross++; cfile[ncross] = f; cname[ncross] = n }
          usedby[n] = usedby[n] " " f
        }
      }
      # Outside internals.
      s = code
      while (match(s, /[A-Za-z]*@[A-Za-z@]*/)) {
        n = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        if (tolower(n) ~ /cdossier/) continue
        if (!((f, n) in readin)) { readin[f, n] = 1; nint++; ifile[nint] = f; iname[nint] = n }
      }
      # Edges.
      s = code
      while (match(s, /\\(RequirePackage|RequirePackageWithOptions|usepackage)(\[[^]]*\])?[ \t]*\{[ \t]*[A-Za-z0-9-]+[ \t]*\}/)) {
        e = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        sub(/^[^{]*\{[ \t]*/, "", e); sub(/[ \t]*\}$/, "", e)
        if (e == "biblatex" || e == "careerdossier-biblatex") {
          print "FORBIDDEN EDGE: " base(f) ": " e; continue
        }
        if (e !~ /^careerdossier-/) continue
        t = e; sub(/^careerdossier-/, "", t)
        m = module(f)
        if (!(m in rank) || !(t in rank) || rank[t] >= rank[m])
          print "AGAINST DIRECTION: " base(f) ": " e
      }
      if (f ~ /\.sty$/ && code ~ /\\LoadClass/)
        print "AGAINST DIRECTION: " base(f) ": \\LoadClass"
    }
    END {
      for (i = 1; i <= nfiles; i++) {
        f = file[i]
        if (!((f, "offer") in hasdecl)) print "NO DECLARATION: " base(f) ": Offers"
        if (!((f, "read") in hasdecl)) print "NO DECLARATION: " base(f) ": Reads"
        n = split(offerlist[f], o, " ")
        for (j = 1; j <= n; j++) {
          if (!((f, stem(o[j])) in defined)) print "STALE OFFER: " base(f) ": " o[j] " (not defined here)"
          else if (usedby[o[j]] == "") print "STALE OFFER: " base(f) ": " o[j] " (no other file uses it)"
        }
        n = split(readlist[f], r, " ")
        for (j = 1; j <= n; j++)
          if (!((f, r[j]) in readin)) print "STALE READ: " base(f) ": \\" r[j]
      }
      for (i = 1; i <= ncross; i++) {
        m = namemod(cname[i])
        if (!(m in owner)) print "UNDECLARED CALL: " base(cfile[i]) ": " cname[i] " (no file for module " m ")"
        else if (!((owner[m], cname[i]) in offered))
          print "UNDECLARED CALL: " base(cfile[i]) ": " cname[i] " (not offered by " base(owner[m]) ")"
      }
      for (i = 1; i <= nint; i++)
        if (!((ifile[i], iname[i]) in declread)) print "UNDECLARED INTERNAL: " base(ifile[i]) ": \\" iname[i]
    }
  ' "$@"
}

# The Work's .sty and .cls files, from manifest.txt.
work=()
for f in $(awk '$1 ~ /^careerdossier-.*\.(sty|cls)$/ { print $1 }' "$root/manifest.txt"); do
  work+=("$root/$f")
done

echo "== ASSERTION: the Work's module edges match its declarations =="
if [ "${#work[@]}" -eq 0 ]; then
  echo "  FAIL: manifest.txt listed no .sty or .cls file, so nothing was scanned."
  fail=1
else
  hits="$(scan "${work[@]}")"
  if [ -n "$hits" ]; then
    printf '%s\n' "$hits" | sed 's/^/  /'
    echo
    echo "  Declare each name in its file's header, or remove the edge;"
    echo "  tests/README.md, \"Module-graph lint\", gives the format."
    fail=1
  else
    echo "  ok: ${#work[@]} files, every crossing declared and every edge downward"
  fi
fi

# control <tree> <verdict> <count> -- the tree yields exactly <count> lines,
# each starting with <verdict>; `ok' expects no line at all.
control() {
  local tree="$1" verdict="$2" count="$3" out got other
  local files=()
  for f in "$fixtures/$tree"/lintfixture-*; do files+=("$f"); done
  out="$(scan "${files[@]}")"
  if [ "$verdict" = "ok" ]; then
    if [ -n "$out" ]; then
      echo "  FAIL: $tree/ should pass, but the scan reported:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
    else
      echo "  ok: $tree/ passes"
    fi
    return
  fi
  # One awk pass counts both, so an empty scan is a count of zero, not a
  # failed search.
  read -r got other <<COUNTS
$(printf '%s\n' "$out" | awk -v v="$verdict: " '
    $0 == "" { next }
    index($0, v) == 1 { n++; next }
    { o++ }
    END { print n + 0, o + 0 }')
COUNTS
  if [ "$got" -ne "$count" ] || [ "$other" -ne 0 ]; then
    echo "  FAIL: $tree/ should give $count x $verdict and nothing else; the scan reported:"
    printf '%s\n' "$out" | sed 's/^/    /'
    fail=1
  else
    echo "  ok: $tree/ gives $count x $verdict"
  fi
}

echo
echo "== CONTROLS: tests/lint/fixtures/modulegraph/ =="
control ok                  ok                  0
control no-declaration      "NO DECLARATION"    1
control undeclared-call     "UNDECLARED CALL"   1
control stale-offer         "STALE OFFER"       2
control undeclared-internal "UNDECLARED INTERNAL" 2
control stale-read          "STALE READ"        1
control against-direction   "AGAINST DIRECTION" 2
control forbidden-edge      "FORBIDDEN EDGE"    2

if [ "$fail" -ne 0 ]; then
  echo
  echo "run-module-graph: FAILED"
  exit 1
fi
echo
echo "run-module-graph: all checks passed."
