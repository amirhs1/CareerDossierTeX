#!/usr/bin/env bash
# run-ctan-archive.sh — the built CTAN archive against CTAN's file rules (#868)
#
# WHAT THIS ASSERTS
#
# That careerdossier-ctan.zip, as `make ctan' built it, breaks none of the
# rules CTAN's upload addendum puts on the files of an upload
# (https://ctan.org/file/help/ctan/CTAN-upload-addendum, "More requirements on
# your upload"), and has the one README the archive is meant to have:
#
#   layout      one top-level directory, named for the package
#   readme      exactly one README, at the top of that directory
#   duplicate   no two files with the same content
#   empty       no empty file and no empty directory
#   clutter     no operating-system or version-control file
#   name        no name with a character outside A-Z a-z 0-9 . _ + -, and
#               none that begins with a dot
#   case        no two paths that differ only in letter case
#   executable  no executable file
#
# tests/lint/ctan-config.lua checks what build.lua is configured to ship. This
# checks what was shipped: a stray file l3build's recursive copy of
# `templates/' picked up is in no list that lint reads.
#
# `executable' is stricter than the addendum, which allows the bit on a real
# script: the archive ships none, so any executable file is a mistake.
#
# HOW IT AVOIDS PASSING BY FINDING NOTHING
#
# The rules run over a listing, one file per line: mode, size, CRC, path. The
# self-test feeds the same rules one listing that is clean and one listing per
# rule that breaks it, and fails unless each is judged as intended. A listing
# is used, not a directory of fixtures, because two of the violations cannot be
# committed: git keeps no empty directory, and macOS cannot hold two paths that
# differ only in case. An archive with no files fails `layout'.
#
# USAGE
#
#   tests/lint/run-ctan-archive.sh              self-test, then the archive
#   tests/lint/run-ctan-archive.sh --self-test  self-test only; needs no archive
#
# `make lint' runs the second form. `make ctan' runs the first, after l3build
# has built the archive. A missing archive fails the first form: a check that
# could not be performed is not a check that passed (#398).
#
# Written for macOS /bin/bash 3.2 as well as modern bash.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
pkg=careerdossier
archive="$root/$pkg-ctan.zip"

# The rules. Reads a listing on stdin: mode, size, CRC, path, separated by
# tabs; a directory's path ends in `/'. Prints one line per violation,
# `<rule><TAB><detail>', and nothing for a clean listing.
judge() {
  awk -F '\t' -v pkg="$pkg" '
    { mode[NR] = $1; size[NR] = $2; crc[NR] = $3; path[NR] = $4; n = NR }
    END {
      files = 0
      for (i = 1; i <= n; i++) {
        p = path[i]
        isdir = (p ~ /\/$/)
        if (!isdir) files++

        # layout: everything sits under <pkg>/.
        if (index(p, pkg "/") != 1) print "layout\t" p " is outside " pkg "/"

        # readme: counted here, judged after the loop.
        base = p; sub(/\/$/, "", base); sub(/^.*\//, "", base)
        if (!isdir && toupper(base) ~ /^README/) {
          readmes++
          if (p != pkg "/README.md") print "readme\t" p " is not " pkg "/README.md"
        }

        # empty: a file of no bytes, or a directory nothing sits under.
        if (!isdir && size[i] == 0) print "empty\t" p " is an empty file"
        if (isdir) {
          used = 0
          for (j = 1; j <= n; j++)
            if (j != i && index(path[j], p) == 1) { used = 1; break }
          if (!used) print "empty\t" p " is an empty directory"
        }

        # clutter and name, on each component of the path.
        parts = split(p, comp, "/")
        for (k = 1; k <= parts; k++) {
          c = comp[k]
          if (c == "") continue
          if (c == ".DS_Store" || c == "__MACOSX" || c == "Thumbs.db" ||
              c == ".git" || c == ".gitignore" || c == ".gitattributes" ||
              c == ".svn" || c == ".hg" || c ~ /~$/)
            print "clutter\t" p
          else if (c ~ /^\./ || c ~ /[^A-Za-z0-9._+-]/)
            print "name\t" p
        }

        # case: two paths equal once lowercased.
        low = tolower(p)
        if (low in seenlow && seenlow[low] != p)
          print "case\t" p " and " seenlow[low]
        seenlow[low] = p

        # duplicate: two non-empty files with one size and one CRC.
        if (!isdir && size[i] > 0) {
          key = size[i] " " crc[i]
          if (key in seenkey) print "duplicate\t" p " and " seenkey[key]
          else seenkey[key] = p
        }

        # executable: any execute bit on a file.
        if (!isdir && mode[i] ~ /x/) print "executable\t" p
      }
      if (files == 0) print "layout\tthe archive holds no files"
      if (readmes != 1) print "readme\t" readmes + 0 " README files; expected exactly one"
    }
  '
}

# A listing of the archive, in the form judge() reads. `zipinfo' gives the
# mode and the size, and `unzip -v' the CRC; both print the path last.
listing() {
  local zip="$1"
  { zipinfo "$zip" | sed 's/^/M /'; unzip -v "$zip" | sed 's/^/C /'; } |
    awk '
      # zipinfo: mode, version, system, size, type, csize, method, date, time, path
      $1 == "M" && length($2) == 10 && ($2 ~ /^[-d][-rwx]+$/) {
        p = $10; for (i = 11; i <= NF; i++) p = p " " $i
        m[p] = $2; s[p] = $5; order[++n] = p
      }
      # unzip -v: length, method, size, ratio, date, time, crc, path
      $1 == "C" && length($8) == 8 && ($8 ~ /^[0-9a-f]+$/) {
        p = $9; for (i = 10; i <= NF; i++) p = p " " $i
        c[p] = $8
      }
      END { for (i = 1; i <= n; i++) { p = order[i]; printf "%s\t%s\t%s\t%s\n", m[p], s[p], c[p], p } }
    '
}

# judge_archive <zip>: judge() over the archive's listing, and one `entries'
# line when listing() did not read every entry: a symbolic link, for one, has a
# mode it does not parse, and would otherwise be neither judged nor counted.
judge_archive() {
  local list have want
  list="$(listing "$1")"
  have="$(printf '%s\n' "$list" | awk 'NF { n++ } END { print n + 0 }')"
  want="$(zipinfo -1 "$1" | awk 'END { print NR }')"
  [ "$have" -eq "$want" ] \
    || printf 'entries\t%s of %s entries were read as a file or a directory\n' "$have" "$want"
  printf '%s\n' "$list" | judge
}

fail=0

# ---------------------------------------------------------------------------
# self-test
# ---------------------------------------------------------------------------

clean_listing() {
  printf '%s\t%s\t%s\t%s\n' \
    drwxr-xr-x 0 00000000 "$pkg/" \
    -rw-r--r-- 100 aaaaaaaa "$pkg/README.md" \
    -rw-r--r-- 200 bbbbbbbb "$pkg/careerdossier-base.sty" \
    drwxr-xr-x 0 00000000 "$pkg/doc/" \
    -rw-r--r-- 300 cccccccc "$pkg/doc/careerdossier.tex"
}

# expect <label> <rule|clean> <extra listing lines...>: the clean listing plus
# the extra lines must be judged with exactly that rule, or as clean.
expect() {
  local label="$1" want="$2" got
  shift 2
  got="$({ clean_listing; [ "$#" -gt 0 ] && printf '%s\n' "$@"; } | judge | cut -f1 | sort -u | tr '\n' ' ')"
  got="${got% }"
  if [ "$want" = clean ] && [ -z "$got" ]; then
    echo "  $label accepted as intended"
  elif [ "$got" = "$want" ]; then
    echo "  $label rejected as intended ($want)"
  else
    echo "  $label JUDGED WRONGLY: expected '$want', got '${got:-clean}'"
    fail=1
  fi
}

t="$(printf '\t')"
echo "== self-test (the lint's own failure modes) =="
expect "a clean listing"            clean
expect "a file beside the package"  layout     "-rw-r--r--${t}10${t}dddddddd${t}stray.txt"
expect "a second README"            readme     "-rw-r--r--${t}10${t}dddddddd${t}$pkg/doc/README.txt"
expect "two files with one content" duplicate  "-rw-r--r--${t}200${t}bbbbbbbb${t}$pkg/copy.sty"
expect "an empty file"              empty      "-rw-r--r--${t}0${t}00000000${t}$pkg/empty.txt"
expect "an empty directory"         empty      "drwxr-xr-x${t}0${t}00000000${t}$pkg/hollow/"
expect "a .DS_Store"                clutter    "-rw-r--r--${t}10${t}dddddddd${t}$pkg/.DS_Store"
expect "a name with a space"        name       "-rw-r--r--${t}10${t}dddddddd${t}$pkg/my file.tex"
expect "a name with an at sign"     name       "-rw-r--r--${t}10${t}dddddddd${t}$pkg/a@b.tex"
expect "a dot file"                 name       "-rw-r--r--${t}10${t}dddddddd${t}$pkg/.hidden"
expect "two names one case apart"   case       "-rw-r--r--${t}10${t}dddddddd${t}$pkg/Careerdossier-Base.sty"
expect "an executable file"         executable "-rwxr-xr-x${t}10${t}dddddddd${t}$pkg/run.sh"

# An empty archive: no clean listing in front of it.
got="$(printf '' | judge | cut -f1 | sort -u | tr '\n' ' ')"
if [ "${got% }" = "layout readme" ]; then
  echo "  an archive with no files rejected as intended (layout readme)"
else
  echo "  an archive with no files JUDGED WRONGLY: got '${got:-clean}'"
  fail=1
fi

# A real zip, for the half that reads one: clean, then with a symbolic link.
zipdir="$root/build/ctan-archive-selftest"
rm -rf "$zipdir"
if mkdir -p "$zipdir/$pkg/doc" \
   && printf 'readme\n' > "$zipdir/$pkg/README.md" \
   && printf 'manual\n' > "$zipdir/$pkg/doc/manual.tex" \
   && ln -s README.md "$zipdir/$pkg/link.md" \
   && (cd "$zipdir" && zip -qry clean.zip "$pkg" -x "$pkg/link.md" \
         && zip -qry link.zip "$pkg"); then
  for want in clean entries; do
    zipfile=clean.zip
    [ "$want" = entries ] && zipfile=link.zip
    got="$(judge_archive "$zipdir/$zipfile" | cut -f1 | sort -u | tr '\n' ' ')"
    got="${got% }"
    if [ "${got:-clean}" = "$want" ]; then
      echo "  a built $zipfile judged as intended ($want)"
    else
      echo "  a built $zipfile JUDGED WRONGLY: expected '$want', got '${got:-clean}'"
      fail=1
    fi
  done
else
  echo "  the test zip COULD NOT BE BUILT (is zip installed?)"
  fail=1
fi

if [ "${1:-}" = --self-test ]; then
  echo
  if [ "$fail" -eq 0 ]; then
    echo "CTAN ARCHIVE LINT SELF-TEST PASSED"
    exit 0
  fi
  echo "CTAN ARCHIVE LINT SELF-TEST FAILED"
  exit 1
fi

# ---------------------------------------------------------------------------
# the built archive
# ---------------------------------------------------------------------------

echo
echo "== the built archive ($pkg-ctan.zip) =="
if [ ! -f "$archive" ]; then
  echo "  $archive NOT FOUND"
  echo "    -> build it with \`make ctan', which runs this check itself"
  fail=1
elif ! command -v zipinfo >/dev/null 2>&1 || ! command -v unzip >/dev/null 2>&1; then
  echo "  zipinfo or unzip NOT FOUND; the archive could not be read"
  fail=1
else
  list="$(listing "$archive")"
  count="$(printf '%s\n' "$list" | awk -F '\t' '$4 !~ /\/$/ { n++ } END { print n + 0 }')"
  verdicts="$(judge_archive "$archive")"
  if [ -n "$verdicts" ]; then
    printf '%s\n' "$verdicts" | sed 's/^\([a-z]*\)	/  \1: /'
    fail=1
  else
    echo "  $count files, no rule broken"
  fi
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "CTAN ARCHIVE LINT PASSED"
  exit 0
fi
echo "CTAN ARCHIVE LINT FAILED"
exit 1
