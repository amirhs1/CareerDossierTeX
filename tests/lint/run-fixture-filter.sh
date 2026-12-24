#!/usr/bin/env bash
# run-fixture-filter.sh — each suite's fixture selection is sound (#359)
#
# `make smoke`, `make layout`, `make extract-test`, and `make tagging` take an
# optional `FIXTURE=<pattern>`. A suite that selects nothing makes none of its
# assertions and reports a pass. For each of those runners this asserts:
#
#   1. `--list` with no pattern names the runner's whole fixture universe and
#      nothing else. The universe has one of two shapes:
#
#      `file`   one selectable name per *.tex in the directory, so the names
#               must equal the directory listing.
#      `group`  tests/tagging only: the selectable unit is a fixture group,
#               because a group's `-untagged` and `-ua2` companions are checked
#               against the base fixture. Every listed group must own a
#               `<group>.tex`, and every .tex must resolve to exactly one listed
#               group, as its own file or as its `-untagged`, `-ua2`, or
#               `-body.inc` companion. The `-body.inc.tex` files cannot stand in
#               for the group list: some groups have none.
#   2. A pattern that matches selects a proper, non-empty subset, and every name
#      in it matches the pattern.
#   3. A pattern that matches nothing exits nonzero.
#   4. An empty pattern selects the full suite, because that is what
#      `make smoke` passes when FIXTURE is unset.
#   5. An unrecognized option is rejected, not taken for a pattern.
#   6. The units a runner's `--jobs` path would dispatch cover the serial
#      universe exactly.
#   7. The Makefile recipes pass FIXTURE and JOBS through.
#
# Every invocation is in `--list` mode, so nothing is compiled.
#
# Requirements: bash. Run from anywhere. No TeX.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

# Guards that answer "could not check" apart from "absent".
# shellcheck source=tests/lib/text.sh
. "$root/tests/lib/text.sh"

fail=0

# Membership without a pipe. `grep -q` exits at the first match, which can kill
# the producer with SIGPIPE, and `pipefail` then reports "not found" for
# something that is there. So every membership test below walks an array.
listed_groups=()
group_is_listed() {
  local candidate
  for candidate in ${listed_groups[@]+"${listed_groups[@]}"}; do
    [ "$candidate" = "$1" ] && return 0
  done
  return 1
}

listed_units=()
unit_is_listed() {
  local candidate
  for candidate in ${listed_units[@]+"${listed_units[@]}"}; do
    [ "$candidate" = "$1" ] && return 0
  done
  return 1
}

# The `group` universe check: the tagging runner's selectable groups against the
# .tex files backing them, in both directions.
check_group_universe() {
  local dir="$1"
  local bad=0 name base suffix remainder file
  local resolved

  for name in ${listed_groups[@]+"${listed_groups[@]}"}; do
    if [ ! -f "$dir/$name.tex" ]; then
      echo "      selectable group with no $name.tex: $name"
      bad=1
    fi
  done

  for file in "$dir"/*.tex; do
    base="$(basename "$file" .tex)"
    resolved=()
    for suffix in -untagged -ua2 -body.inc; do
      if [[ "$base" == *"$suffix" ]]; then
        remainder="${base%"$suffix"}"
        group_is_listed "$remainder" && resolved+=("$remainder")
      fi
    done
    group_is_listed "$base" && resolved+=("$base")

    if [ "${#resolved[@]}" -eq 0 ]; then
      echo "      fixture file belongs to no selectable group: $base.tex"
      bad=1
    elif [ "${#resolved[@]}" -gt 1 ]; then
      echo "      $base.tex resolves to ${#resolved[@]} groups (${resolved[*]}): ambiguous"
      bad=1
    fi
  done

  return "$bad"
}

# suite | a pattern that must match at least one but not all of its fixtures
#       | universe shape: `file` (one selectable name per .tex) or `group`
suites=(
  "smoke|bad-medium|file"
  "layout|two-page|file"
  "extraction|statement|file"
  "tagging|cv-subsection|group"
)

for spec in "${suites[@]}"; do
  IFS='|' read -r suite pattern universe <<EOF
$spec
EOF
  runner="$root/tests/$suite/run.sh"
  echo "== tests/$suite/run.sh =="

  if [ ! -x "$runner" ]; then
    echo "  MISSING or non-executable runner: $runner"; fail=1; continue
  fi

  # 0. The runner has a `--list` branch. One without it would take `--list` for a
  #    fixture pattern and compile the whole suite, so the source is searched
  #    before the runner is invoked. The runners spell the branch identically, so
  #    one pattern matches them all.
  if ! grep -qE -- '--list\)[[:space:]]*list_only=1' "$runner"; then
    echo "  NO --list BRANCH in $runner. Not invoking it: without that branch"
    echo "    every check below compiles the entire suite instead of listing it."
    fail=1; continue
  fi

  # 1. The unfiltered universe agrees with the fixture files on disk, in the
  #    form that can actually fail for this runner's universe shape.
  listed="$("$runner" --list)"
  listed_sorted="$(printf '%s\n' "$listed" | sort)"
  listed_groups=()
  while IFS= read -r name; do
    [ -n "$name" ] && listed_groups+=("$name")
  done <<EOF
$listed
EOF

  if [ "$universe" = group ]; then
    universe_out="$(check_group_universe "$root/tests/$suite")"
    rc=$?
    if [ "$rc" -eq 0 ]; then
      n_files="$(cd "$root/tests/$suite" && ls *.tex | wc -l | tr -d '[:space:]')"
      echo "  --list names all ${#listed_groups[@]} fixture groups, backed by all $n_files .tex files"
    else
      echo "  UNIVERSE MISMATCH: --list and tests/$suite/*.tex disagree."
      printf '%s\n' "$universe_out"
      fail=1
    fi
  else
    # The `file` shape: the selectable names are exactly the *.tex basenames. A
    # heredoc terminator has to sit at column 0, so the `EOF` lines below are not
    # indented with their loops.
    ondisk="$(cd "$root/tests/$suite" && for f in *.tex; do echo "${f%.tex}"; done)"
    ondisk_sorted="$(printf '%s\n' "$ondisk" | sort)"
    if [ "$listed_sorted" != "$ondisk_sorted" ]; then
      echo "  UNIVERSE MISMATCH: --list and tests/$suite/*.tex disagree."
      # These two loops only elaborate a mismatch already reported, so they read
      # text_contains_line as a boolean. That is safe here: `$name` is non-empty and
      # neither list can be the unavailable sentinel, so the third state cannot
      # arise.
      while IFS= read -r name; do
        [ -n "$name" ] || continue
        if ! text_contains_line "$ondisk_sorted" "$name"; then
          echo "      selected but no such fixture file: $name"
        fi
      done <<EOF
$listed_sorted
EOF
      while IFS= read -r name; do
        [ -n "$name" ] || continue
        if ! text_contains_line "$listed_sorted" "$name"; then
          echo "      fixture file never selected: $name"
        fi
      done <<EOF
$ondisk_sorted
EOF
      fail=1
    else
      # guard-ok: display only. This count is printed, never compared, and the
      # assertion it accompanies was already made by the string equality above.
      n_all="$(printf '%s\n' "$listed" | grep -c . || true)"
      echo "  --list names all $n_all fixtures and no others"
    fi
  fi

  # 2. A matching pattern selects a proper, non-empty subset, and every selected
  #    name contains it.
  subset="$("$runner" --list "$pattern")"
  rc=$?
  # guard-ok: a zero is the explicit failure branch below, not the passing one —
  # `n_subset -eq 0` is reported as SELECTED NOTHING, and a zero `n_all` makes
  # the `-ge` comparison true and is reported as SELECTED ALL. Both fail loudly.
  n_subset="$(printf '%s\n' "$subset" | grep -c . || true)"
  n_all="$(printf '%s\n' "$listed" | grep -c . || true)"
  if [ "$rc" -ne 0 ]; then
    echo "  PATTERN '$pattern' EXITED $rc but matches fixtures"; fail=1
  elif [ "$n_subset" -eq 0 ]; then
    echo "  PATTERN '$pattern' SELECTED NOTHING, expected a subset"; fail=1
  elif [ "$n_subset" -ge "$n_all" ]; then
    echo "  PATTERN '$pattern' SELECTED ALL $n_all fixtures, expected a subset"
    fail=1
  else
    stray=0
    while IFS= read -r name; do
      [ -n "$name" ] || continue
      case "$name" in
        *$pattern*) ;;
        *) echo "  SELECTED '$name' does not match '$pattern'"; stray=1 ;;
      esac
    done <<EOF
$subset
EOF
    if [ "$stray" -eq 0 ]; then
      echo "  '$pattern' selects $n_subset of $n_all, all of them matching"
    else
      fail=1
    fi
  fi

  # 3. A pattern matching nothing must fail the run.
  nomatch_out="$("$runner" no-such-fixture-anywhere 2>&1)"
  rc=$?
  if [ "$rc" -eq 0 ]; then
    echo "  NON-MATCHING PATTERN EXITED 0. A run that selected no fixture"
    echo "    passes every assertion this suite makes, and reports so."
    fail=1
  else
    # A nonzero exit whose reason could not be read has not been shown to be the
    # documented one.
    text_contains "$nomatch_out" 'NO FIXTURE MATCHES'
    case "$?" in
      0) echo "  a pattern matching nothing exits $rc and says so" ;;
      1)
        echo "  NON-MATCHING PATTERN failed without saying why:"
        printf '%s\n' "$nomatch_out" | sed 's/^/    /' | head -5
        fail=1
        ;;
      *)
        echo "  NON-MATCHING PATTERN produced no checkable output, so it has"
        echo "    not been shown to fail for the documented reason."
        fail=1
        ;;
    esac
  fi

  # 4. The empty pattern is the full suite: `make smoke` passes it by default.
  empty_listed="$("$runner" --list "")"
  if [ "$(printf '%s\n' "$empty_listed" | sort)" != "$listed_sorted" ]; then
    echo "  EMPTY PATTERN did not select the full suite — this is what"
    echo "    'make $suite' passes when FIXTURE is unset."
    fail=1
  else
    echo "  the empty pattern selects the full suite"
  fi

  # 5. An unknown option must be rejected, not silently taken as a pattern.
  "$runner" --no-such-option > /dev/null 2>&1
  rc=$?
  if [ "$rc" -eq 0 ]; then
    echo "  UNKNOWN OPTION ACCEPTED (exit 0)"; fail=1
  else
    echo "  an unknown option is rejected (exit $rc)"
  fi

  # 6. Fan-out: where a runner has a `--jobs` path, the units it would dispatch
  #    must cover the serial universe exactly. The checks above look only at
  #    `--list`, so none of them sees a fan-out that drops a unit.
  if grep -qE -- '--list-units\)[[:space:]]*list_units_only=1' "$runner"; then
    listed_units=()
    while IFS= read -r name; do
      [ -n "$name" ] && listed_units+=("$name")
    done <<EOF
$("$runner" --list-units)
EOF
    unit_bad=0
    for name in ${listed_groups[@]+"${listed_groups[@]}"}; do
      if ! unit_is_listed "$name"; then
        echo "      fixture never dispatched under --jobs: $name"
        unit_bad=1
      fi
    done
    # An extra unit is allowed only when it is named for a listed fixture, as
    # smoke's comparison of the manual with a fixture is.
    for name in ${listed_units[@]+"${listed_units[@]}"}; do
      group_is_listed "$name" && continue
      owned=0
      for base in ${listed_groups[@]+"${listed_groups[@]}"}; do
        case "$name" in "$base"-*) owned=1; break ;; esac
      done
      if [ "$owned" -eq 0 ]; then
        echo "      dispatched unit belongs to no listed fixture: $name"
        unit_bad=1
      fi
    done
    if [ "$unit_bad" -eq 0 ]; then
      echo "  --jobs dispatches all ${#listed_groups[@]} fixtures as ${#listed_units[@]} units"
    else
      echo "  DISPATCH MISMATCH: the serial and parallel paths select"
      echo "    different fixtures."
      fail=1
    fi
  fi
done

# 7. The Makefile passes the variables through. A recipe that dropped FIXTURE
#    would run the whole suite: slow, not wrong, and so easy to miss.
echo "== Makefile pass-through =="
makefile="$root/Makefile"
# A literal tab: neither `\t` in an ERE nor an escaped pattern reads the same
# way under ugrep and GNU grep.
tab="$(printf '\t')"
for suite in smoke layout extraction tagging; do
  # tests/extraction/run.sh is reached through the `extract-test` target.
  #
  # The recipe line is extracted first and then examined with `case`: a
  # whole-line match would assert the exact argument list, which is more than
  # the contract needs.
  recipe="$(grep -F "${tab}tests/$suite/run.sh" "$makefile" | head -1)"
  if [ -z "$recipe" ]; then
    echo "  tests/$suite/run.sh is not invoked from the Makefile at all"
    fail=1
    continue
  fi
  case "$recipe" in
    *'"$(FIXTURE)"'*)
      echo "  tests/$suite/run.sh receives \"\$(FIXTURE)\"" ;;
    *)
      echo "  tests/$suite/run.sh is not invoked with \"\$(FIXTURE)\" in the Makefile"
      fail=1 ;;
  esac
  # Where the runner has a fan-out path, the recipe must pass JOBS to it.
  if grep -qE -- '--list-units\)[[:space:]]*list_units_only=1' \
       "$root/tests/$suite/run.sh"; then
    case "$recipe" in
      *'$(if $(JOBS),--jobs $(JOBS))'*)
        echo "  tests/$suite/run.sh receives \$(JOBS)" ;;
      *)
        echo "  tests/$suite/run.sh has a --jobs path the Makefile cannot reach"
        fail=1 ;;
    esac
  fi
done
if ! grep -qF "${tab}l3build check \$(TEST)" "$makefile"; then
  echo "  the regression target does not pass \$(TEST) to l3build check"
  fail=1
else
  echo "  l3build check receives \$(TEST)"
fi

echo
[ "$fail" -eq 0 ] && echo "FIXTURE-SELECTION CONTRACT HELD" \
                  || echo "FIXTURE-SELECTION CONTRACT VIOLATED"
exit "$fail"
