#!/usr/bin/env bash
# run-version-declarations.sh — one version and one date across the Work (#258)
#
# Every file of the Work declares its own name, date, and version to LaTeX:
#
#   \ProvidesExplPackage {careerdossier-base} {<date>} {<version>}
#
# LaTeX writes the values to the log without comparing them, and no baseline
# records them, so a release that missed one file would pass every suite. This
# lint asserts, over `manifest.txt` and the root sources together:
#
#   1. every .sty and .cls the manifest lists under "The Work" exists and
#      carries a \ProvidesExpl{Package,Class} declaration;
#   2. every declaration parses into a {name} {date} {version} triple;
#   3. all the {date} {version} pairs are identical;
#   4. every declared {name} is its own file's basename without extension; and
#   5. the declaring files and the manifest's Work list are the same set.
#
# It does not compare the version with the latest git tag, `CHANGELOG.md`, or
# the manual's upgrade section: between releases those differ from the
# declarations on a correct tree.
#
# A run that parses no Work file fails. The trees under fixtures/version/ pin
# one verdict each, through the same function.
#
# Requirements: bash and awk. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fixtures="$here/fixtures/version"

# Reads the "The Work" section of a manifest and prints the .sty and .cls
# filenames it lists, one per line, in manifest order.
#
# The section runs from the `The Work` heading to the underline of the heading
# that follows it; the heading's own underline is stepped over. Anything that is
# not a bare .sty or .cls filename in the first column is ignored.
#
# The underline is matched as `^---`, not `^-{3,}$`: the awks this runs under do
# not agree on interval expressions.
read -r -d '' awk_work <<'AWK'
BEGIN { inwork = 0; underline = 0 }
{
  if (!inwork) {
    if ($0 ~ /^The Work[ \t]*$/) { inwork = 1; underline = 1 }
    next
  }
  if ($0 ~ /^---/) {
    if (underline) { underline = 0; next }
    exit
  }
  if ($1 ~ /\.(sty|cls)$/) print $1
}
AWK

# Reads one source file and prints a single tab-separated record:
#
#   PARSED       <name> <date> <version>
#   UNPARSEABLE  -      -      -          a \ProvidesExpl* line nothing could be read from
#   NONE         -      -      -          no \ProvidesExpl* line at all
#
# The two failures have different fixes: a mistyped argument list, and a file
# that never declared itself. Comment lines are dropped first, so prose quoting a
# declaration cannot satisfy the check.
read -r -d '' awk_decl <<'AWK'
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
BEGIN { seen = 0; parsed = 0 }
{
  line = $0
  sub(/^[ \t]+/, "", line)
  if (line ~ /^%/) next
  if (line !~ /\\ProvidesExpl(Package|Class)/) next
  seen = 1
  if (match(line, /\\ProvidesExpl(Package|Class)[ \t]*[{][^{}]*[}][ \t]*[{][^{}]*[}][ \t]*[{][^{}]*[}]/)) {
    seg = substr(line, RSTART, RLENGTH)
    split(seg, parts, /[{}]/)
    printf "PARSED\t%s\t%s\t%s\n", trim(parts[2]), trim(parts[4]), trim(parts[6])
    parsed = 1
    exit
  }
}
END {
  if (parsed) exit
  if (seen) print "UNPARSEABLE\t-\t-\t-"
  else print "NONE\t-\t-\t-"
}
AWK

# Checks one tree: a directory holding a manifest and the sources it lists.
# Prints one status line per file, plus a detail line naming the fix for each
# failure. Returns 1 on any failure; the number of Work files seen is left in
# $work_seen.
work_seen=0
lint_tree() {
  local dir="$1"
  local manifest="$dir/manifest.txt"
  local work files decl state name date version file base
  local reference_date="" reference_version="" bad=0

  if [ ! -f "$manifest" ]; then
    printf '  %-28s %s\n' "$(basename "$dir")" "NO MANIFEST"
    printf '    -> %s\n' "expected a manifest at $manifest"
    return 1
  fi

  work="$(awk "$awk_work" "$manifest")"

  # Every root source's declaration, whether or not the manifest lists it,
  # recorded before any verdict: the reference pair comes from the Work files, and
  # the set comparison needs the others.
  files=""
  for file in "$dir"/*.sty "$dir"/*.cls; do
    [ -f "$file" ] || continue
    base="$(basename "$file")"
    decl="$(awk "$awk_decl" "$file")"
    files="$files$base	$decl
"
  done

  # The reference pair is the commonest one among the Work files, not the first,
  # so a single mistyped file is named as the outlier.
  local pairs
  pairs="$(printf '%s' "$files" | CDOSSIER_WORK="$work" awk -F'\t' '
    BEGIN {
      n = split(ENVIRON["CDOSSIER_WORK"], w, "\n")
      for (i = 1; i <= n; i++) if (w[i] != "") inwork[w[i]] = 1
    }
    $2 == "PARSED" && ($1 in inwork) {
      key = $4 "\t" $5
      if (!(key in count)) order[++seen] = key
      count[key]++
    }
    END {
      best = ""; bestn = -1
      for (i = 1; i <= seen; i++) if (count[order[i]] > bestn) { bestn = count[order[i]]; best = order[i] }
      if (best != "") print best
    }')"
  reference_date="$(printf '%s' "$pairs" | cut -f1)"
  reference_version="$(printf '%s' "$pairs" | cut -f2)"

  # With no parseable declaration there is no reference to quote, and a message
  # reading `declaring { } { }` would look like the lint's own bug.
  local reference="{ $reference_date } { $reference_version }"
  [ -n "$reference_version" ] || reference="the version and date the rest of the Work carries"

  # Direction 1: every file the manifest calls part of the Work.
  local line status detail
  while IFS= read -r base; do
    [ -n "$base" ] || continue
    work_seen=$((work_seen + 1))
    status="OK"
    detail=""
    version=""
    date=""
    name=""
    if [ ! -f "$dir/$base" ]; then
      status="MISSING FILE"
      detail="manifest.txt lists $base under \"The Work\", but no such file exists"
    else
      line="$(printf '%s' "$files" | awk -F'\t' -v b="$base" '$1 == b { print; exit }')"
      state="$(printf '%s' "$line" | cut -f2)"
      name="$(printf '%s' "$line" | cut -f3)"
      date="$(printf '%s' "$line" | cut -f4)"
      version="$(printf '%s' "$line" | cut -f5)"
      case "$state" in
        NONE)
          status="NO DECLARATION"
          detail="add \\ProvidesExplPackage or \\ProvidesExplClass to $base, declaring $reference"
          ;;
        UNPARSEABLE)
          status="UNPARSEABLE DECLARATION"
          detail="$base declares itself but no { date } { version } pair could be read; the form is \\ProvidesExpl{Package,Class} {name} {date} {version}"
          ;;
        *)
          if [ "$name" != "${base%.*}" ]; then
            # Identity before values: a wrong name is the more misleading defect, and one
            # declaration can carry both.
            status="NAME MISMATCH"
            detail="$base declares itself as { $name }; a Work file's \\ProvidesExpl* name must be its own basename, ${base%.*}"
          elif [ "$version" != "$reference_version" ]; then
            status="VERSION MISMATCH"
            detail="$base declares { $date } { $version }; the rest of the Work declares $reference"
          elif [ "$date" != "$reference_date" ]; then
            status="DATE MISMATCH"
            detail="$base declares { $date } { $version }; the rest of the Work declares $reference"
          fi
          ;;
      esac
    fi
    printf '  %-28s %-24s %s\n' "$base" "$status" "${version:-}"
    if [ -n "$detail" ]; then
      printf '    -> %s\n' "$detail"
      bad=1
    fi
  done <<EOF
$work
EOF

  # Direction 2: every declaring source the manifest does not list.
  local nl='
'
  while IFS="$(printf '\t')" read -r base state _ _ _; do
    [ -n "$base" ] || continue
    [ "$state" = "NONE" ] && continue
    case "$nl$work$nl" in
      *"$nl$base$nl"*) continue ;;
    esac
    printf '  %-28s %-24s\n' "$base" "NOT IN MANIFEST"
    printf '    -> %s\n' "$base declares itself with \\ProvidesExpl* but is absent from manifest.txt \"The Work\"; add it there or remove the declaration"
    bad=1
  done <<EOF
$files
EOF

  return "$bad"
}

fail=0

echo "== version and date across the Work =="
lint_tree "$root" || fail=1

if [ "$work_seen" -eq 0 ]; then
  echo "  NO WORK FILES FOUND — the lint is not matching anything"
  fail=1
else
  echo "  $work_seen Work files checked"
fi

# Self-check. One tree per verdict, so a checker that stopped detecting a
# mismatch — or started rejecting a consistent tree — fails here.
echo
echo "== fixtures (the lint's own failure modes) =="
self_check() {
  local tree="$1" expected="$2" out rc
  out="$(work_seen=0; lint_tree "$fixtures/$tree")"
  rc=$?
  if [ "$expected" = "OK" ]; then
    if [ "$rc" -ne 0 ]; then
      echo "  $tree EXPECTED PASS but the lint reported:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
    else
      echo "  $tree accepted as intended"
    fi
    return
  fi
  if [ "$rc" -eq 0 ]; then
    echo "  $tree EXPECTED FAILURE but the lint passed it"
    fail=1
    return
  fi
  # A check that could not run is not a report about the lint's message.
  case "$out" in
    '')
      echo "  $tree PRODUCED NO CHECKABLE OUTPUT: '$expected' was never looked"
      echo "    for, so the rejection has not been shown to be the intended one."
      fail=1
      ;;
    *"$expected"*) echo "  $tree rejected as intended ($expected)" ;;
    *)
      echo "  $tree FAILED for the wrong reason: expected '$expected', got:"
      printf '%s\n' "$out" | sed 's/^/    /'
      fail=1
      ;;
  esac
}

self_check consistent          "OK"
self_check version-mismatch    "VERSION MISMATCH"
self_check date-mismatch       "DATE MISMATCH"
self_check no-declaration      "NO DECLARATION"
self_check unparseable         "UNPARSEABLE DECLARATION"
self_check wrong-name          "NAME MISMATCH"
self_check missing-file        "MISSING FILE"
self_check not-in-manifest     "NOT IN MANIFEST"

echo
if [ "$fail" -eq 0 ]; then
  echo "VERSION DECLARATION LINT PASSED"
else
  echo "VERSION DECLARATION LINT FAILED"
fi
exit "$fail"
