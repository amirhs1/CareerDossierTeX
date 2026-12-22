#!/usr/bin/env bash
# run-accented-spellings.sh — one ASCII spelling of `resume` (#543)
#
# `CONTRIBUTING.md`, "One ASCII spelling for a word that has one", says an
# English word with an ordinary ASCII spelling is written that way even where a
# loanword accent would be defensible. This asserts that no tracked file spells
# `resume` with an accent on the first `e`, the second, or both, precomposed or
# decomposed.
#
# It says nothing about other accented characters: the extraction and tagging
# fixtures carry accented names on purpose. Control 2 asserts that the search
# cannot reach them, so the ban needs no exception list.
#
# The needles are built by `printf` from octal escapes, so this file does not
# match itself. The search is perl's index() over bytes, because no regex engine
# on the path is reliable here: `git grep -F` and `-E` miss an `e` followed by a
# combining accent, and `git grep -P` matches raw bytes only where PCRE is not in
# UTF mode. The needles reach perl through the environment, so that no escape
# expansion comes between the two.
#
# Control 1 writes each accented spelling to its own scratch file and runs the
# same search over it.
#
# Requirements: bash, git, and perl. Run from anywhere. No TeX.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fail=0

# The four byte sequences, as octal escapes: the header says why. U+00E9 is
# \303\251 and U+0301 is \314\201. None carries a leading `r`, so one set covers
# both cases, and none is a substring of any accented name the fixtures use.
P1="$(printf '\303\251sum')"    # precomposed accent on the first e
P2="$(printf '\314\201sum')"    # decomposed accent on the first e
P3="$(printf 'sum\303\251')"    # precomposed accent on the second e
P4="$(printf 'sume\314\201')"   # decomposed accent on the second e
export P1 P2 P3 P4

# A `printf` that did not emit the bytes would give every search below a wrong
# needle and report a clean tree. Length is in bytes, so LC_ALL=C.
check_len() { # <name> <needle> <expected bytes>
  local got
  got="$(LC_ALL=C printf '%s' "$2" | wc -c | tr -d ' ')"
  if [ "$got" != "$3" ]; then
    echo "FAIL: needle $1 is $got bytes, expected $3."
    echo "      Every search below would be over the wrong pattern."
    exit 1
  fi
}
check_len P1 "$P1" 5
check_len P2 "$P2" 5
check_len P3 "$P3" 5
check_len P4 "$P4" 6

# scan -- reads NUL-separated paths on stdin, prints `path:line: text` for every
# line holding any of the four needles. The assertion and both controls run it.
scan() {
  LC_ALL=C perl -0 -ne '
    my $f = $_;
    chomp $f;
    next unless -f $f;
    open(my $fh, "<", $f) or next;
    binmode $fh;
    {
      # -0 set the record separator to NUL for the path list on stdin; the file
      # being scanned is still read by lines.
      local $/ = "\n";
      while (my $l = <$fh>) {
        next unless index($l, $ENV{P1}) >= 0 || index($l, $ENV{P2}) >= 0
                 || index($l, $ENV{P3}) >= 0 || index($l, $ENV{P4}) >= 0;
        $l =~ s/\n\z//;
        print "$f:$.: $l\n";
      }
    }
    close $fh;
  '
}

# This file must not match its own needles: an editor that precomposed an escape
# sequence would otherwise break the guard silently.
if [ -n "$(printf '%s\0' "$0" | scan)" ]; then
  echo "FAIL: $(basename "$0") matches its own needles."
  echo "      Build them from octal escapes so this file stays ASCII."
  exit 1
fi

echo "== ASSERTION: no tracked file spells 'resume' with an accent =="
hits="$(git -C "$root" ls-files -z | scan)"
if [ -n "$hits" ]; then
  echo "$hits" | sed 's/^/  /'
  echo
  echo "  Each line above spells 'resume' with an accent. Write it in ASCII:"
  echo "    the resume class, a resume entry, Resume - <name>"
  echo '  See CONTRIBUTING.md, "One ASCII spelling for a word that has one".'
  fail=1
else
  echo "  none"
fi

scratch="$root/build/accented-spellings-selftest"
rm -rf "$scratch"
mkdir -p "$scratch"

echo
echo "== CONTROL 1: the search still finds every spelling it bans =="
# Planted with printf so the bytes stay out of every tracked file. One file per
# spelling, so that a partial blind spot is reported as one.
plant() { # <octal-escaped spelling> <slug> <description>
  printf "a $1 b\\n" > "$scratch/$2.txt"
  if [ -n "$(printf '%s\0' "$scratch/$2.txt" | scan)" ]; then
    echo "  OK: $3 is matched."
  else
    echo "  FAIL: $3 is NOT matched, so the assertion above reports nothing"
    echo "        whether or not the tree is clean."
    fail=1
  fi
}
plant 'r\303\251sum\303\251'   both-pre    "both accents, precomposed"
plant 'r\303\251sume'          first-pre   "first accent, precomposed"
plant 'resum\303\251'          second-pre  "second accent, precomposed"
plant 're\314\201sume\314\201' both-comb   "both accents, decomposed"
plant 're\314\201sume'         first-comb  "first accent, decomposed"
plant 'resume\314\201'         second-comb "second accent, decomposed"

echo
echo "== CONTROL 2: the ban does not reach the fixtures' accented names =="
# The accented names the fixtures use are deliberate coverage. If a wider needle
# started matching them, this reports it here.
printf 'Zo\303\253 Dvo\305\231\303\241k Montr\303\251al Jos\303\251 \305\201ukasz \304\260pek \303\205ngstr\303\266m r\303\251view\n' \
  > "$scratch/names.txt"
if [ -n "$(printf '%s\0' "$scratch/names.txt" | scan)" ]; then
  echo "  FAIL: a needle matches a deliberate fixture name. Narrow the needle;"
  echo "        do not change the fixtures."
  fail=1
else
  echo "  OK: no deliberate accented name is caught."
fi

rm -rf "$scratch"

echo
if [ "$fail" -eq 0 ]; then
  echo "ACCENTED SPELLING LINT PASSED"
else
  echo "ACCENTED SPELLING LINT FAILED"
fi
exit "$fail"
