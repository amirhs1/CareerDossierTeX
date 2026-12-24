#!/usr/bin/env bash
# work.sh — what the lints read of the Work: its file list and its code.
#
# A library, sourced rather than executed. Needs awk, and no TeX.

# work_files <manifest>
#
# Prints the .sty and .cls names in the first column of the manifest's section
# "The Work", one per line, in its order. The section runs from that heading to
# the underline of the next one; its own underline is stepped over. Returns 1
# when it finds no name, or no readable manifest: a caller that went on would
# check nothing.
#
# The underline is matched as `^---', not `^-{3,}$': the awks this runs under do
# not agree on interval expressions.
work_files() {
  [ -r "$1" ] || return 1
  awk '
    !inwork {
      if ($0 ~ /^The Work[ \t]*$/) { inwork = 1; underline = 1 }
      next
    }
    /^---/ {
      if (underline) { underline = 0; next }
      exit
    }
    $1 ~ /\.(sty|cls)$/ { print $1; found = 1 }
    END { exit !found }
  ' "$1"
}

# TEX_STRIP_AWK: an awk function to put in front of a program,
# awk "$TEX_STRIP_AWK"'...'. tex_strip(line) is the line without its TeX
# comment. A comment runs from the first `%' that an even number of backslashes
# precedes: `\%' is a percent sign, and `\\%' a line break and then a comment.
# shellcheck disable=SC2034  # the caller reads it
TEX_STRIP_AWK='
function tex_strip(line,   i, j, slashes) {
  for (i = 1; i <= length(line); i++) {
    if (substr(line, i, 1) != "%") continue
    slashes = 0
    for (j = i - 1; j >= 1 && substr(line, j, 1) == "\\"; j--) slashes++
    if (slashes % 2 == 0) return substr(line, 1, i - 1)
  }
  return line
}
'
