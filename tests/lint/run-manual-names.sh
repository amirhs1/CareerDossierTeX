#!/usr/bin/env bash
# run-manual-names.sh — the PDF manual's names and version (#263)
#
# LaTeX typesets a manual that documents a misspelled or removed command without
# complaint. This lint reads doc/careerdossier.tex as text and asserts four
# things:
#
#   1. No private LaTeX3 name (`\__cdossier_...`) appears (`AGENTS.md`,
#      "Conventions a linter cannot express").
#   2. Every public name the manual mentions -- `\CDossier...`,
#      `\MakeCDossier...`, and the `CDossier...` environments -- appears in a
#      file the manifest lists under "The Work". A removed name the upgrade
#      section must still show is declared in manual-retired-names.txt and
#      allowed only there.
#   3. The version and date the manual declares match the ones the Work
#      declares, and so does README.md's "current release" block. The versions
#      the upgrade section mentions are history and are not compared.
#   4. Every public name the Work defines is documented in the manual.
#
# Check (2) asks whether the name occurs in the Work at all, not whether it
# occurs in a definition: a stricter form would have to know every way a name can
# be bound, and would report the lint's gaps as the manual's.
#
# It ends by running itself against tests/lint/fixtures/manualfixture-*.tex, one
# verdict each.
#
# Requirements: bash, awk, sed, and mktemp. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

# Output guards that answer "could not check" apart from "absent".
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"

fixtures="$here/fixtures"

manual="$root/doc/careerdossier.tex"
readme="$root/README.md"

# ---------------------------------------------------------------------------
# The Work, and the names it declares.
# ---------------------------------------------------------------------------

# The .sty and .cls filenames the manifest lists under "The Work", with the
# section parse of run-version-declarations.sh. The list only bounds where a name
# may live.
work_files() {
  awk '
    /^The Work$/            { inwork = 1; next }
    /^Distributed with the/ { inwork = 0 }
    /^Not distributed$/     { inwork = 0 }
    inwork && $1 ~ /\.(sty|cls)$/ { print $1 }
  ' "$root/manifest.txt"
}

# Every public name the Work mentions anywhere, definition or use, one per line.
work_names() {
  local file
  for file in $(work_files); do
    [ -f "$root/$file" ] || continue
    cat "$root/$file"
  done | awk '
    {
      line = $0
      while (match(line, /\\?(Make)?CDossier[A-Za-z]+/)) {
        name = substr(line, RSTART, RLENGTH)
        sub(/^\\/, "", name)
        print name
        line = substr(line, RSTART + RLENGTH)
      }
    }
  ' | sort -u
}

# Every public name the manual mentions, one per line, without the macros the
# manual defines for itself, \CDossierManualVersion and \CDossierManualDate.
manual_names() {
  local file="$1"
  awk '
    # Names the file defines itself are not claims about the Work.
    /\\newcommand[{]\\[A-Za-z]+[}]/ {
      line = $0
      while (match(line, /\\newcommand[{]\\[A-Za-z]+[}]/)) {
        defn = substr(line, RSTART, RLENGTH)
        sub(/^\\newcommand[{]\\/, "", defn)
        sub(/[}]$/, "", defn)
        local[defn] = 1
        line = substr(line, RSTART + RLENGTH)
      }
    }
    {
      line = $0
      while (match(line, /\\?(Make)?CDossier[A-Za-z]+/)) {
        name = substr(line, RSTART, RLENGTH)
        sub(/^\\/, "", name)
        seen[name] = 1
        line = substr(line, RSTART + RLENGTH)
      }
    }
    END {
      for (name in seen)
        if (!(name in local))
          print name
    }
  ' "$file" | sort -u
}

# Every public name the Work defines, one per line, with TeX comments removed
# first. Check (4) needs a different set from work_names() above: a comment may
# record that a name has become private, and asking the manual to document that
# name would contradict check (1).
#
# A TeX comment runs from the first unescaped `%` to the end of the line, so
# `\%` starts none.
work_defined_names() {
  local file
  for file in $(work_files); do
    [ -f "$root/$file" ] || continue
    cat "$root/$file"
  done | awk '
    {
      line = $0
      out = ""
      while (length(line) > 0) {
        i = index(line, "%")
        if (i == 0) { out = out line; break }
        slashes = 0
        j = i - 1
        while (j >= 1 && substr(line, j, 1) == "\\") { slashes++; j-- }
        if (slashes % 2 == 1) {
          out = out substr(line, 1, i)
          line = substr(line, i + 1)
          continue
        }
        out = out substr(line, 1, i - 1)
        break
      }
      print out
    }
  ' | awk '
    {
      line = $0
      while (match(line, /\\?(Make)?CDossier[A-Za-z]+/)) {
        name = substr(line, RSTART, RLENGTH)
        sub(/^\\/, "", name)
        print name
        line = substr(line, RSTART + RLENGTH)
      }
    }
  ' | sort -u
}

# ---------------------------------------------------------------------------
# The four checks, each over one file so the self-check can drive them.
# ---------------------------------------------------------------------------

# 1. No private LaTeX3 name.
check_private_names() {
  local file="$1" hits
  hits="$(grep -n '\\__cdossier_' "$file" 2>/dev/null)"
  if [ -n "$hits" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "PRIVATE NAME"
    printf '%s\n' "$hits" | sed 's/^/    -> /'
    printf '    -> %s\n' "a private LaTeX3 name is not public interface; document the public command instead"
    return 1
  fi
  printf '  %-32s %s\n' "$(basename "$file")" "no private names"
  return 0
}

# 2. Every public name exists in the Work, or is a retired name kept to its
# section.
# The manual's section "Upgrading from an earlier release" has to name what a
# release removed. Those names are declared in manual-retired-names.txt, each
# with the release that removed it, and accepted only inside that section. The
# check also fails a retired name the Work defines again, and one the manual no
# longer mentions.
#
# The list is an optional second argument, for the self-check. A missing list
# fails as NO RETIRED LIST; a list with no entries is a valid list of none.
upgrade_heading='\section{Upgrading from an earlier release}'

# The file with its upgrade section removed: from that heading up to the next
# \section, or to the end. The heading reaches awk through the environment:
# `awk -v` would read its backslash as an escape.
outside_upgrade_section() {
  HEADING="$upgrade_heading" awk '
    index($0, ENVIRON["HEADING"]) == 1 { skip = 1; next }
    skip && /^\\section[{]/ { skip = 0 }
    !skip { print }
  ' "$1"
}

check_public_names() {
  local file="$1" retired_from="${2:-$here/manual-retired-names.txt}"
  local declared defined names outside retired name release bad=0 checked=0 kept=0
  local nl='
'
  declared="$(work_names)"

  if [ -z "$declared" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO WORK NAMES FOUND"
    printf '    -> %s\n' "the Work declares no CDossier name, so this check cannot have run; manifest.txt or the sources are unreadable"
    return 1
  fi

  names="$(manual_names "$file")"
  if [ -z "$names" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO NAMES FOUND"
    printf '    -> %s\n' "the manual mentions no public name at all, which no real manual does; the extraction has stopped matching"
    return 1
  fi

  if [ ! -r "$retired_from" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO RETIRED LIST"
    printf '    -> %s\n' "$retired_from is missing or unreadable, so no retired name can be told from a misspelling"
    return 1
  fi
  # Name and release, one pair per line; comments and blank lines dropped.
  retired="$(sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$retired_from" \
    | awk '{ print $1, $2 }')"

  report() {
    if [ "$bad" -eq 0 ]; then
      printf '  %-32s %s\n' "$(basename "$file")" "$1"
    fi
    printf '    -> %s\n' "$2"
    bad=1
  }

  # Every entry is a name and a release, and the Work does not define it.
  defined="$(work_defined_names)"
  while read -r name release; do
    [ -n "$name" ] || continue
    case "$release" in
      v[0-9]*.[0-9]*.[0-9]*) ;;
      *) report "MALFORMED RETIRED ENTRY" "'$name $release' in $(basename "$retired_from") is not a name and a release such as v0.7.0" ;;
    esac
    case "$nl$defined$nl" in
      *"$nl$name$nl"*) report "RETIRED NAME DEFINED IN THE WORK" "\\$name is listed as removed in $release, but the Work defines it" ;;
    esac
    case "$nl$names$nl" in
      *"$nl$name$nl"*) ;;
      *) report "STALE RETIRED ENTRY" "\\$name is listed as retired but $(basename "$file") no longer mentions it; delete the entry" ;;
    esac
  done <<< "$retired"

  local retired_names
  retired_names="$(printf '%s\n' "$retired" | awk 'NF { print $1 }')"
  outside="$(outside_upgrade_section "$file" | manual_names -)"

  for name in $names; do
    checked=$((checked + 1))
    case "$nl$retired_names$nl" in
      *"$nl$name$nl"*)
        case "$nl$outside$nl" in
          *"$nl$name$nl"*) report "RETIRED NAME OUTSIDE THE UPGRADE SECTION" "\\$name is retired, so only \"Upgrading from an earlier release\" may name it" ;;
          *) kept=$((kept + 1)) ;;
        esac
        continue
        ;;
    esac
    case "$nl$declared$nl" in
      *"$nl$name$nl"*) continue ;;
    esac
    report "UNKNOWN NAME" "\\$name is documented but appears in no file of the Work"
  done

  [ "$bad" -eq 0 ] && printf '  %-32s %s\n' "$(basename "$file")" "$checked public names: $((checked - kept)) in the Work, $kept retired and kept to the upgrade section"
  return "$bad"
}

# 3. The declared release, in the manual and in README.md, against the Work's.
# run-version-declarations.sh checks that the Work agrees with itself.
work_release() {
  local file decl
  for file in $(work_files); do
    [ -f "$root/$file" ] || continue
    decl="$(awk '
      /\\ProvidesExpl(Package|Class)/ {
        if (match($0, /[{][ ]*[0-9]{4}-[0-9]{2}-[0-9]{2}[ ]*[}][ ]*[{][ ]*[0-9]+\.[0-9]+\.[0-9]+[ ]*[}]/)) {
          field = substr($0, RSTART, RLENGTH)
          gsub(/[{}  ]/, " ", field)
          split(field, part, " ")
          for (i = 1; i <= 4; i++)
            if (part[i] != "") { out = out part[i] " " }
          print out
          exit
        }
      }
    ' "$root/$file")"
    if [ -n "$decl" ]; then
      printf '%s' "$decl" | awk '{ print $2 " " $1 }'
      return 0
    fi
  done
  return 1
}

check_declared_release() {
  local file="$1" kind="$2" reference version date bad=0
  reference="$(work_release)"
  if [ -z "$reference" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO WORK RELEASE FOUND"
    printf '    -> %s\n' "no Work file carries a parseable \\ProvidesExpl* declaration; run-version-declarations.sh owns that failure"
    return 1
  fi
  set -- $reference
  local ref_version="$1" ref_date="$2"

  case "$kind" in
    manual)
      version="$(awk 'match($0, /\\newcommand[{]\\CDossierManualVersion[}][{][^}]*[}]/) {
                        field = substr($0, RSTART, RLENGTH)
                        sub(/.*[}][{]/, "", field); sub(/[}]$/, "", field)
                        print field; exit }' "$file")"
      date="$(awk 'match($0, /\\newcommand[{]\\CDossierManualDate[}][{][^}]*[}]/) {
                     field = substr($0, RSTART, RLENGTH)
                     sub(/.*[}][{]/, "", field); sub(/[}]$/, "", field)
                     print field; exit }' "$file")"
      ;;
    readme)
      # The fenced block under "The current release is:", whose first line is
      # `v<x>.<y>.<z> — <name>`. Only the version is read.
      version="$(awk '
        /^The current release is:/ { armed = 1; next }
        armed && /^```/            { infence = !infence; if (!infence) exit; next }
        armed && infence && match($0, /^v[0-9]+\.[0-9]+\.[0-9]+/) {
          print substr($0, 2, RLENGTH - 1); exit
        }' "$file")"
      date=""
      ;;
  esac

  if [ -z "$version" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO DECLARED RELEASE"
    printf '    -> %s\n' "no release declaration was found in $(basename "$file"); the shape this lint reads has changed, so nothing was compared"
    return 1
  fi

  if [ "$version" != "$ref_version" ]; then
    printf '  %-32s %-24s %s\n' "$(basename "$file")" "VERSION MISMATCH" "$version"
    printf '    -> %s\n' "$(basename "$file") declares $version; the Work declares $ref_version"
    bad=1
  fi

  if [ -n "$date" ] && [ "$date" != "$ref_date" ]; then
    printf '  %-32s %-24s %s\n' "$(basename "$file")" "DATE MISMATCH" "$date"
    printf '    -> %s\n' "$(basename "$file") declares $date; the Work declares $ref_date"
    bad=1
  fi

  [ "$bad" -eq 0 ] && printf '  %-32s %-24s %s\n' "$(basename "$file")" "release matches the Work" "$version"
  return "$bad"
}


# 4. Every public name the Work defines is documented in the manual: the mirror
# of check (2), with no exemption to declare.
check_documented_names() {
  local file="$1" defined_from="${2:-}"
  local defined documented name bad=0
  local nl='
'

  # The defined set is an optional second argument, one name per line, for the
  # self-check: a fixture manual cannot document every name of the Work. It
  # defaults to the Work's.
  if [ -n "$defined_from" ]; then
    defined="$(sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$defined_from" | sort -u)"
  else
    defined="$(work_defined_names)"
  fi
  if [ -z "$defined" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO WORK NAMES FOUND"
    printf '    -> %s\n' "the Work defines no CDossier name outside comments, so this check cannot have run; manifest.txt or the sources are unreadable"
    return 1
  fi

  documented="$(manual_names "$file")"
  if [ -z "$documented" ]; then
    printf '  %-32s %s\n' "$(basename "$file")" "NO NAMES FOUND"
    printf '    -> %s\n' "the manual mentions no public name at all, which no real manual does; the extraction has stopped matching"
    return 1
  fi

  for name in $defined; do
    case "$nl$documented$nl" in
      *"$nl$name$nl"*) continue ;;
    esac
    if [ "$bad" -eq 0 ]; then
      printf '  %-32s %s\n' "$(basename "$file")" "UNDOCUMENTED NAME"
    fi
    printf '    -> %s\n' "\\$name is defined in the Work but appears nowhere in $(basename "$file")"
    bad=1
  done

  if [ "$bad" -ne 0 ]; then
    printf '    %s\n' "Document the name in doc/careerdossier.tex, or -- if it should"
    printf '    %s\n' "not be public -- rename it to \\__cdossier_<module>_<action>:<sig>."
    printf '    %s\n' "See issue #468."
    return 1
  fi

  printf '  %-32s %s\n' "$(basename "$file")" "every public name documented"
  return 0
}

# ---------------------------------------------------------------------------
# The run.
# ---------------------------------------------------------------------------

fail=0

echo "== the manual's names =="
if [ ! -f "$manual" ]; then
  printf '  %-32s %s\n' "doc/careerdossier.tex" "MISSING"
  printf '    -> %s\n' "the manual CTAN requires is absent; see issue #263"
  fail=1
else
  check_private_names "$manual" || fail=1
  check_public_names  "$manual" || fail=1
  check_documented_names "$manual" || fail=1
fi

echo
echo "== the declared release =="
if [ -f "$manual" ]; then
  check_declared_release "$manual" manual || fail=1
fi
check_declared_release "$readme" readme || fail=1

# Self-check. One fixture per verdict, so a checker that stopped detecting a
# defect — or started rejecting a correct manual — fails here.
echo
echo "== fixtures (the lint's own failure modes) =="

# The release fixtures carry @WORK-VERSION@ and @WORK-DATE@ where the value must
# be the Work's, and the check reads a copy with work_release's values put in
# their place, so a release bump edits no fixture. The copy keeps the fixture's
# name, so the report names the fixture.
release_scratch="$(mktemp -d "${TMPDIR:-/tmp}/manual-names.XXXXXX")" || exit 1
trap 'rm -rf "$release_scratch"' EXIT
with_work_release() {
  local src="$1" dest version="" date=""
  dest="$release_scratch/$(basename "$src")"
  read -r version date <<< "$(work_release)"
  sed -e "s/@WORK-VERSION@/$version/g" -e "s/@WORK-DATE@/$date/g" "$src" > "$dest"
  printf '%s' "$dest"
}

# A public-names fixture reads a fixture retired list, the fourth argument; the
# default declares none.
self_check() {
  local fixture="$1" fn="$2" expected="$3" retired="${4:-manual-retired-none.txt}" out rc
  case "$fn" in
    private) out="$(check_private_names "$fixtures/$fixture")" ;;
    public)  out="$(check_public_names  "$fixtures/$fixture" "$fixtures/$retired")" ;;
    release) out="$(check_declared_release "$(with_work_release "$fixtures/$fixture")" manual)" ;;
    documented) out="$(check_documented_names "$fixtures/$fixture" "$fixtures/manual-defined-names.txt")" ;;
  esac
  rc=$?
  if [ "$expected" = "OK" ]; then
    if [ "$rc" -ne 0 ]; then
      echo "  $fixture EXPECTED PASS but the lint reported:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
    else
      echo "  $fixture accepted as intended"
    fi
    return
  fi
  if [ "$rc" -eq 0 ]; then
    echo "  $fixture EXPECTED FAILURE but the lint passed it"
    fail=1
    return
  fi
  # A check that could not run is not a report about the lint's message.
  case "$out" in
    '')
      echo "  $fixture PRODUCED NO CHECKABLE OUTPUT: '$expected' was never looked"
      echo "    for, so the rejection has not been shown to be the intended one."
      fail=1
      ;;
    *"$expected"*) echo "  $fixture rejected as intended ($expected)" ;;
    *)
      echo "  $fixture FAILED for the wrong reason: expected '$expected', got:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
      ;;
  esac
}

self_check manualfixture-ok.tex       private "OK"
self_check manualfixture-ok.tex       public  "OK"
self_check manualfixture-ok.tex       release "OK"
self_check manualfixture-private.tex  private "PRIVATE NAME"
self_check manualfixture-unknown.tex  public  "UNKNOWN NAME"
self_check manualfixture-version.tex  release "VERSION MISMATCH"
self_check manualfixture-date.tex     release "DATE MISMATCH"
self_check manualfixture-nonames.tex  public  "NO NAMES FOUND"

# Check (2)'s retired names: one fixture list or fixture manual per verdict.
# The missing list is named but never created.
self_check manualfixture-retired.tex          public "OK"                    manual-retired-fixture.txt
self_check manualfixture-retired-outside.tex  public "RETIRED NAME OUTSIDE"  manual-retired-fixture.txt
self_check manualfixture-retired-stale.tex    public "STALE RETIRED ENTRY"   manual-retired-fixture.txt
self_check manualfixture-retired-defined.tex  public "RETIRED NAME DEFINED"  manual-retired-defined.txt
self_check manualfixture-retired.tex          public "MALFORMED RETIRED"     manual-retired-malformed.txt
self_check manualfixture-ok.tex               public "NO RETIRED LIST"       manual-retired-missing.txt
self_check manualfixture-retired-unknown.tex  public "UNKNOWN NAME"          manual-retired-fixture.txt

# Check (4), against a fixture Work of three names: one manual documents all
# three, the other leaves one out.
self_check manualfixture-alldocumented.tex documented "OK"
self_check manualfixture-documented.tex    documented "UNDOCUMENTED NAME"

echo
if [ "$fail" -ne 0 ]; then
  echo "manual-name lint: FAIL"
  exit 1
fi
echo "manual-name lint: OK"
