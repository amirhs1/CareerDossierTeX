#!/usr/bin/env bash
# run.sh -- PDF metadata on the DEFAULT (untagged) build path.
#
# Every other suite that sees a /Lang sees one the kernel put there:
# all thirteen fixtures that produce one pass \DocumentMetadata{lang=en}, and
# \DocumentMetadata is what writes the catalog entry in that case (#276). The package's
# own contribution -- the derived `pdflang' in careerdossier-metadata -- is
# therefore invisible to the existing suites, and so is anything that breaks it.
# This suite exists to look at the path a user actually takes when they do not
# opt into tagging.
#
# What it asserts:
#
#   * every class emits a catalog /Lang on the default path;
#   * a document's own \hypersetup{pdflang=...} reaches the PDF unchanged --
#     including the en-GB form the manual advertises;
#   * so does a \DocumentMetadata{lang=...}, which is the other route in and the
#     one the module cannot see through hyperref;
#   * the profile's `language' key reaches /Lang in every class, a document's
#     own pdflang still beats it, and under \DocumentMetadata the kernel's tag
#     stays and a disagreeing key is reported once (#288);
#   * /Lang survives careerdossier-components being loaded AFTER hyperref;
#   * the derived /Title is the same string on the default and tagged paths;
#   * a document's own \title and \author, passed through hyperref's
#     pdfusetitle, win over the derived /Title and /Author on both paths (#740).
#
# The last one is the exception to the "default path" framing, and is here
# because it has nowhere better to be: it is a question about the Info
# dictionary, which is this suite's subject, and it cannot be asked from one
# path alone. #428, where the tagged path shipped `Cover Letter -- Name'
# against the default path's `Cover Letter – Name' from identical source.
#
# The load-order check is the one with teeth. Without \DocumentMetadata the
# kernel's PDF management is inactive, so hyperref writes the catalog from its
# own `begindocument' chunk (/Lang(\@pdflang) in hluatex.def). A pdflang set after
# that chunk runs is simply not in the file, and nothing is logged. The four
# classes load this package before hyperref, so their chunk happens to come
# first; a document that loads the package directly, after hyperref, does not
# get that for free. careerdossier-metadata declares a \DeclareHookRule to
# state the requirement, and this is the fixture that fails without it. /Title
# and /Author cannot fail this way -- they go to the Info dictionary at
# \end{document} -- which is why this suite is about /Lang specifically.
#
# READING THE CATALOG. Do not reach for `strings | grep' here. On the default
# path nothing sets compresslevel, so the catalog is inside a compressed object
# stream and a text search of the file finds nothing whether or not /Lang is
# present -- a false negative that reads exactly like the bug. (That is how
# #276 came to be reported against behaviour that was in fact working: the
# tagging fixtures set compresslevel=0 and were visible, the default-path builds
# were not.) These fixtures therefore turn compression off explicitly, and every
# assertion is paired with a positive control so a build that produced nothing
# cannot pass by silence.
#
# Requirements: lualatex. Run from anywhere.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
work="${TMPDIR:-/tmp}/careerdossier-metadata-$$"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work"

export TEXINPUTS="$here:$root:${TEXINPUTS:-}"
fail=0

if ! command -v lualatex >/dev/null 2>&1; then
  echo "MISSING required command: lualatex"
  exit 1
fi

# The glyph guard (#693): one small build, before any fixture compiles, that
# must prove it typeset real glyphs. A nullfont build can still write a
# catalog, an /Info dictionary, and /Lang, so the checks below need not notice
# an empty page.
# shellcheck source=tests/lib/fanout.sh
. "$root/tests/lib/fanout.sh"
# shellcheck source=tests/lib/runner.sh
. "$root/tests/lib/runner.sh"
fanout_warm_fonts "$root/build/glyph-guard/metadata" || exit 1

record_failure() {
  echo "  FAIL: $1"
  fail=1
}

compile_fixture() {
  local source="$1" job="$2"
  if ! runner_lualatex 1 "$work/$job.stdout" -output-directory="$work" \
      -jobname="$job" "$here/$source"; then
    # The work directory is temporary and is gone by the time anyone reads a CI
    # log, so the transcript has to be in the log itself.
    record_failure "$source did not compile"
    tail -20 "$work/$job.stdout" | sed 's/^/    /'
    return 1
  fi
}

# Assert the catalog's /Lang, and prove the reading method works on this file.
#
# The positive control is not ceremony. Both halves of this check are searches
# for a string in a PDF, and a search that finds nothing looks the same whether
# the entry is absent, the build failed, or the file is compressed. Requiring
# /Type /Catalog to be found by the same method on the same file rules out the
# last two.
check_lang() {
  local job="$1" expected="$2"
  local pdf="$work/$job.pdf" found

  if ! grep -qa '/Type */Catalog' "$pdf"; then
    record_failure "$job: cannot read the catalog, so its /Lang check proves nothing"
    return
  fi

  found="$(grep -oa '/Lang *([A-Za-z-]*)' "$pdf" | head -1 | tr -d ' ')"
  if [ -z "$found" ]; then
    record_failure "$job has no catalog /Lang"
  elif [ "$found" != "/Lang($expected)" ]; then
    record_failure "$job has $found, expected /Lang($expected)"
  else
    echo "  $job: $found"
  fi
}

echo "== default path: every class emits /Lang =="
for base in resume letter cv statement; do
  if compile_fixture "$base-default.tex" "$base-default"; then
    check_lang "$base-default" en
  fi
done
echo

echo "== a document's own language is what reaches the PDF =="
if compile_fixture resume-user-lang.tex resume-user-lang; then
  check_lang resume-user-lang en-GB
fi
# The other route in. \hypersetup lands in hyperref's \@pdflang, which the
# module reads; \DocumentMetadata{lang=...} does not, so a module reading only
# \@pdflang overwrites it with the derived `en' and says nothing. `de' is a
# language this project would never derive, so a pass here cannot come from the
# value happening to match.
if compile_fixture resume-documentmetadata-lang.tex resume-documentmetadata-lang; then
  check_lang resume-documentmetadata-lang de
fi
echo

# Count careerdossier-metadata's warnings in a fixture's log, and require the
# count given. l3msg wraps a long message, so the count keys on the first line,
# which never wraps; the fix the warning names is on a line of its own for the
# same reason, and is checked separately where a warning is expected.
check_metadata_warnings() {
  local job="$1" expected="$2" log="$work/$1.log" count
  if [ ! -s "$log" ]; then
    record_failure "$job: no log, so its warning count proves nothing"
    return
  fi
  count="$(grep -c 'Package careerdossier-metadata Warning:' "$log")"
  if [ "$count" != "$expected" ]; then
    record_failure "$job logs $count careerdossier-metadata warning(s), expected $expected"
  fi
}

echo "== the profile's language key reaches /Lang in every class =="
# #288. Every fixture here omits \DocumentMetadata on purpose: under it the
# kernel writes /Lang itself, which would mask the key exactly as every tagged
# fixture once masked the derived `en' (#276). `fr-CA' is a tag the package
# would never derive, so a pass cannot come from the default.
for base in resume letter cv statement; do
  if compile_fixture "$base-language.tex" "$base-language"; then
    check_lang "$base-language" fr-CA
    check_metadata_warnings "$base-language" 0
  fi
done
# The top level of the precedence: a document's own pdflang beats the key.
if compile_fixture resume-language-user-lang.tex resume-language-user-lang; then
  check_lang resume-language-user-lang en-GB
  check_metadata_warnings resume-language-user-lang 0
fi
# Under \DocumentMetadata the kernel's tag stays, and the disagreement is
# reported once, with the fix it names.
if compile_fixture resume-language-documentmetadata.tex resume-language-documentmetadata; then
  check_lang resume-language-documentmetadata de
  check_metadata_warnings resume-language-documentmetadata 1
  if ! grep -qF '\DocumentMetadata{lang=fr-CA}' "$work/resume-language-documentmetadata.log"; then
    record_failure "resume-language-documentmetadata: the warning does not name \\DocumentMetadata{lang=fr-CA}"
  fi
fi
echo

echo "== /Lang survives the package being loaded after hyperref =="
if compile_fixture components-after-hyperref.tex components-after-hyperref; then
  check_lang components-after-hyperref en
fi
echo

echo "== the derived /Title is the same on both build paths =="
# Everything above this line is about the default path, because
# \DocumentMetadata writes those catalog entries itself and hides what the
# package contributes (#428). /Title is the one field where the comparison is the
# subject: both paths carry it, they disagreed, and no suite could see it.
#
# The two writers serialise the same string differently -- hyperref's
# \pdfstringdef emits a literal PDF string with octal escapes, the kernel's PDF
# management emits a hex string -- so a byte comparison of the two files would
# report a difference that is only syntax. title_hex normalises both to the
# UTF-16BE code units they encode, which is the level at which "the same title"
# is a meaningful claim.
#
# The expected value is written out as hex rather than as text because that is
# what the assertion compares; in readable form it is
#
#   Cover Letter <U+2013 EN DASH> Metadata Fixture
#
# and it is built here from the string, not copied out of a build, so a fixture
# cannot pass by agreeing with whatever the package currently emits.
expected_title_hex="\
0043006F0076006500720020004C0065007400740065007200202013\
0020004D00650074006100640061007400610020004600690078007400750072\
0065"

# Read an Info dictionary string -- /Title or /Author -- as uppercase UTF-16BE
# hex, BOM removed.
#
# The pattern deliberately requires a string value -- `(' or `<'. A tagged file
# also carries /Title keys whose values are a name (in the role map) and an
# indirect reference (in the structure tree), and matching those would compare
# the wrong thing while looking like it worked. Exactly one string-valued
# instance of the key is expected, and info_hex fails rather than guessing if
# that is not what it finds.
info_hex() {
  local pdf="$1" key="$2" raw count
  count="$(grep -ac "/$key *[(<][^)>]*[)>]" "$pdf")"
  if [ "$count" != "1" ]; then
    return 1
  fi
  raw="$(grep -ao "/$key *[(<][^)>]*[)>]" "$pdf")"
  printf '%s\n' "$raw" | awk -v key="$key" '
    BEGIN { for (n = 32; n < 127; n++) ord[sprintf("%c", n)] = n }
    {
      s = $0
      sub("^/" key "[ ]*", "", s)
      delim = substr(s, 1, 1)
      s = substr(s, 2, length(s) - 2)
      if (delim == "<") {
        out = toupper(s)
      } else {
        out = ""
        i = 1
        while (i <= length(s)) {
          c = substr(s, i, 1)
          if (c == "\\") {
            oct = substr(s, i + 1, 3)
            if (oct ~ /^[0-7][0-7][0-7]$/) {
              v = 0
              for (k = 1; k <= 3; k++) { v = v * 8 + (substr(oct, k, 1) + 0) }
              out = out sprintf("%02X", v)
              i += 4
              continue
            }
            c = substr(s, i + 1, 1)
            i += 2
          } else {
            i += 1
          }
          out = out sprintf("%02X", ord[c])
        }
      }
      sub(/^FEFF/, "", out)
      print out
    }'
}

# Read one fixture's Info string and check it against the expected value. The
# reading and the checking are separate from the two-path comparison below, and
# the value is kept whether or not it matched: a run where both paths are wrong
# in the same way and a run where they disagree are different defects, and this
# suite should be able to say which one it is looking at.
read_info() {
  local job="$1" key="$2" expected="$3" found

  found="$(info_hex "$work/$job.pdf" "$key")"
  if [ -z "$found" ]; then
    record_failure "$job: no single string-valued /$key, so its check proves nothing"
    return 1
  fi
  if [ "$found" != "$expected" ]; then
    record_failure "$job has /$key $found, expected $expected"
  else
    echo "  $job: /$key $found"
  fi
  printf '%s\n' "$found" >"$work/$job.$key"
}

# The UTF-16BE code units an ASCII string encodes, as uppercase hex.
#
# Expected values are built from the string here rather than copied out of a
# build, so a fixture cannot pass by agreeing with whatever the package
# currently emits. Only awk is used: iconv and xxd are not guaranteed on the
# CI image, and every string this is applied to is ASCII by fixture design.
ascii_utf16be_hex() {
  printf '%s' "$1" | awk '
    BEGIN { for (n = 32; n < 127; n++) ord[sprintf("%c", n)] = n }
    {
      out = ""
      for (i = 1; i <= length($0); i++) { out = out sprintf("00%02X", ord[substr($0, i, 1)]) }
      print out
    }'
}

title_default=""
title_tagged=""
if compile_fixture letter-title-default.tex letter-title-default; then
  read_info letter-title-default Title "$expected_title_hex" &&
    title_default="$(cat "$work/letter-title-default.Title")"
fi
if compile_fixture letter-title-tagged.tex letter-title-tagged; then
  read_info letter-title-tagged Title "$expected_title_hex" &&
    title_tagged="$(cat "$work/letter-title-tagged.Title")"
fi
# The issue's own assertion, stated in its own right rather than inferred from
# the two above. Both halves must have been read for the paths to be said to
# agree, so a fixture that stopped building cannot make this pass by silence.
if [ -n "$title_default" ] && [ -n "$title_tagged" ]; then
  if [ "$title_default" = "$title_tagged" ]; then
    echo "  both paths agree"
  else
    record_failure "the two build paths derive different /Title strings"
  fi
else
  record_failure "one of the two paths produced no /Title to compare"
fi
echo

echo "== a user's own '--' is spelled the same on both paths =="
# #439, and the half #428 left out of scope. That one removed the
# package's own `--' from the derived string; this one is about a `--' the
# package did not write and only composes in, which no change to the builder's
# own spelling can reach.
#
# Both routes out of `name' are checked, because they are different code paths
# into the Info dictionary and only one of them goes through the title builder:
# /Title carries the name behind a doctype, /Author carries it alone. A fix
# applied to the builder alone would pass the first and fail the second.
#
# The expected strings are built here from their parts rather than copied out of
# a build, so neither can pass by agreeing with whatever the package currently
# emits. `2013' is EN DASH, the spelling the manual documents and the one the
# default path has always shipped; ascii_utf16be_hex is ASCII-only, hence the
# splice.
en_dash_hex=2013
expected_ligature_title_hex="\
$(ascii_utf16be_hex 'Cover Letter ')$en_dash_hex\
$(ascii_utf16be_hex ' Metadata Fixture')$en_dash_hex\
$(ascii_utf16be_hex 'Twin')"
expected_ligature_author_hex="\
$(ascii_utf16be_hex 'Metadata Fixture')$en_dash_hex$(ascii_utf16be_hex 'Twin')"

# The four below are written and read only through `eval` -- in the loop that
# follows and in the comparison after it -- so shellcheck sees neither end and
# reports each as unused. The initialisation is load-bearing rather than
# defensive: it is what makes the `[ -n "$d" ]` test report "produced no /$key"
# for a fixture that failed to compile, instead of tripping `set -u`.
# shellcheck disable=SC2034
ligature_default_title=""
# shellcheck disable=SC2034
ligature_tagged_title=""
# shellcheck disable=SC2034
ligature_default_author=""
# shellcheck disable=SC2034
ligature_tagged_author=""
for job in letter-ligature-default letter-ligature-tagged; do
  if compile_fixture "$job.tex" "$job"; then
    read_info "$job" Title "$expected_ligature_title_hex" &&
      eval "ligature_${job#letter-ligature-}_title=\"\$(cat '$work/$job.Title')\""
    read_info "$job" Author "$expected_ligature_author_hex" &&
      eval "ligature_${job#letter-ligature-}_author=\"\$(cat '$work/$job.Author')\""
  fi
done
# Stated in its own right, as for #428 above: "both wrong in the same way" and
# "the two disagree" are different defects, and this suite should say which one
# it is looking at rather than leave it to be inferred from the two checks
# above.
for key in title author; do
  eval "d=\$ligature_default_$key; t=\$ligature_tagged_$key"
  if [ -n "$d" ] && [ -n "$t" ]; then
    if [ "$d" = "$t" ]; then
      echo "  both paths agree on /$key"
    else
      record_failure "the two build paths spell a user's '--' differently in /$key"
    fi
  else
    record_failure "one of the two paths produced no /$key to compare"
  fi
done
echo

echo "== a document's own /Title and /Author survive on both paths =="
# #440, and the counterpart to the section above: that one is about the
# value this package derives, this one about the value it must not derive.
#
# The tagged half is the fixture the bug was reported against. hyperref's
# \DocumentMetadata driver writes pdftitle and pdfauthor into the kernel's PDF
# management and leaves \@pdftitle and \@pdfauthor defined and empty, which is
# exactly what an unset field looks like, so the detector read "the document
# supplied nothing" and the derived values overwrote the user's. Nothing was
# logged and the document compiled cleanly.
#
# The default half is not ceremony either. The manual promises this behaviour
# without qualifying the path, and the fix adds a second reading to a detector
# the default path also runs through; a regression that traded one path for the
# other would otherwise pass. It is the "unchanged, shown rather than asserted"
# half of the issue's acceptance criteria.
expected_override_title_hex="$(ascii_utf16be_hex 'Override Fixture Title')"
expected_override_author_hex="$(ascii_utf16be_hex 'Override Fixture Author')"
for job in letter-override-default letter-override-tagged; do
  if compile_fixture "$job.tex" "$job"; then
    read_info "$job" Title "$expected_override_title_hex"
    read_info "$job" Author "$expected_override_author_hex"
  fi
done
echo

echo "== a document's own \\title and \\author under pdfusetitle win on both paths =="
# #740. hyperref's `pdfusetitle' copies \title into /Title only when no
# pdftitle has been set by then -- at the first page on the default path, and
# through the kernel's title support at the last page on the tagged one. The
# derived /Title was set at \begin{document}, earlier than either, so the
# document's own \title lost on both paths while careerdossier-metadata's
# header promises that a value the document sets itself is left untouched.
#
# `pdfusetitle' copies \author into /Author the same way, and the derived
# /Author used to win over it for the same reason, so the fixtures give both.
# Both expected strings are built here from their parts, not copied out of a
# build, and neither is a value this profile would derive.
expected_usetitle_title_hex="$(ascii_utf16be_hex 'Usetitle Fixture Own Title')"
expected_usetitle_author_hex="$(ascii_utf16be_hex 'Usetitle Fixture Own Author')"
for job in resume-usetitle-default resume-usetitle-tagged; do
  if compile_fixture "$job.tex" "$job"; then
    read_info "$job" Title "$expected_usetitle_title_hex"
    read_info "$job" Author "$expected_usetitle_author_hex"
  fi
done
echo

echo "== a document's own '--' is upstream's to spell, and the paths differ =="
# #442, and the only check in this suite that asserts the two paths
# DISAGREE. Read the reason before changing it.
#
# The three sections above converge the paths because the string is the
# package's to compose. This one does not, because the string is not: since
# #440 a value the document sets is passed through untouched, and the two
# writers spell it differently. hyperref's \pdfstringdef applies TeX's input
# ligatures on the default path; under \DocumentMetadata the kernel's PDF
# management writes the Info dictionary and \pdfstringdef never runs.
#
# #442 weighed accepting this, reporting it upstream, and working around it
# here, and settled on accept-and-document. Working around it would mean
# rewriting values the package deliberately does not touch, and would still
# reach only the two fields it knows about. So the behaviour is documented in
# the manual ("Overriding the derived metadata") and pinned here, which is
# what stops "accepted" from decaying into "unnoticed".
#
# pdfsubject is the load-bearing field, not a third example. Nothing in
# careerdossier-metadata reads or writes it, so it cannot be diverging
# because of anything this package did -- and it diverges identically to the
# two fields the package does handle. That is the evidence for the manual's
# claim that the cause is upstream, and the reason the workaround was declined.
# Measured the same way outside this repository: `article' + `hyperref' with no
# CareerDossierTeX file loaded at all diverges identically (2026-08-16,
# LuaHBTeX 1.24.0 / TeX Live 2026).
#
# THIS CHECK IS SELF-RETIRING. It fails if hyperref or the LaTeX kernel ever
# makes the two paths agree, and that failure is the notification, not a
# regression: the manual then documents behaviour that no longer happens. The
# repair in that case is to delete this section and its two fixtures and
# correct the manual -- never to make the package converge the values itself,
# which is the option #442 declined.
#
# Expected values are built here from their parts rather than copied out of a
# build, so neither path can pass by agreeing with whatever it currently emits.
# en_dash_hex is the constant the #439 block above defines; ascii_utf16be_hex
# is ASCII-only, hence the splice on the default side.
for job in letter-passthrough-default letter-passthrough-tagged; do
  if compile_fixture "$job.tex" "$job"; then
    for field in Title Author Subject; do
      case "$job" in
        *-default)
          expected="$(ascii_utf16be_hex 'Passthrough ')$en_dash_hex$(ascii_utf16be_hex " $field")"
          ;;
        *-tagged)
          expected="$(ascii_utf16be_hex "Passthrough -- $field")"
          ;;
      esac
      read_info "$job" "$field" "$expected"
    done
  fi
done
# Stated in its own right, as the two sections above do. "Both paths converted"
# and "both paths passed through" are failures this suite should be able to
# tell apart from "the two disagree", and only the last one is what ships.
for field in Title Author Subject; do
  pt_default="$work/letter-passthrough-default.$field"
  pt_tagged="$work/letter-passthrough-tagged.$field"
  if [ -s "$pt_default" ] && [ -s "$pt_tagged" ]; then
    if [ "$(cat "$pt_default")" != "$(cat "$pt_tagged")" ]; then
      echo "  the two paths spell /$field differently, as the manual documents"
    else
      record_failure \
        "the two build paths now agree on a document's own /$field -- read the note above this check before treating that as a regression"
    fi
  else
    record_failure "one of the two paths produced no /$field to compare"
  fi
done
echo

echo "== stored user text reaches /Title and /Author as its text =="
# #687. The statement's `title' and the profile's `name' both hold `\emph' and
# `\_', and both reach the Info dictionary. Before the fix the title builder
# expanded the stored title a second time, and `\emph' stopped the build at
# \begin{document} -- so the compile itself is the first assertion here.
#
# The expected strings are the text the reader sees on the page: `\emph'
# changes the font and adds no characters, and `\_' is an underscore. They are
# built here from their parts rather than copied out of a build; `2013' is the
# EN DASH separator the #428 block above documents.
expected_stored_title_hex="\
$(ascii_utf16be_hex 'Teaching Statement for Analysis and Notes_One ')$en_dash_hex\
$(ascii_utf16be_hex ' Ada Lovelace_Byron')"
expected_stored_author_hex="$(ascii_utf16be_hex 'Ada Lovelace_Byron')"
for job in statement-stored-text-default statement-stored-text-tagged; do
  if compile_fixture "$job.tex" "$job"; then
    read_info "$job" Title "$expected_stored_title_hex"
    read_info "$job" Author "$expected_stored_author_hex"
  fi
done
echo

if [ "$fail" -eq 0 ]; then
  echo "ALL METADATA FIXTURES PASSED"
else
  echo "METADATA FIXTURES FAILED"
fi
exit "$fail"
