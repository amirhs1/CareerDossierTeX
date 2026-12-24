#!/usr/bin/env bash
# check-parallel.sh — run `make check`'s independent targets concurrently.
#
# It asks the Makefile which targets `check` runs, dispatches each one as its own
# `make <target>`, and replays their captured output in the Makefile's order.
# Every assertion is made by the suite itself. `make check-serial` dispatches the
# same targets one at a time.
#
# The default for --jobs, and why it is 4, belong to the Makefile header, which
# also says why this is not `make -j`. The accounting assertion below is the
# other reason: a makefile has nowhere to put it.
#
# WHAT IT ASSERTS BEYOND THE SUITES
#
# A check can report green without doing the work, and a worker that dies before
# its suite ran leaves no failure behind, only an absence. So:
#
#   - ACCOUNTING. Every dispatched target must leave a result file. The run
#     fails when one did not, and names it.
#   - FONT CACHE. One small build proves, before any worker starts, that
#     LuaLaTeX typesets real glyphs here; see fanout_warm_fonts in
#     tests/lib/fanout.sh.
#   - BIBER CACHE. Each worker gets its own cache, because concurrent biber runs
#     corrupt a shared one, and one probe extraction proves that biber can
#     unpack here at all; see "Biber cache isolation" below.
#
# WHERE IT RUNS
#
# macOS /bin/bash 3.2 as well as modern bash: no `wait -n` (bash >= 4.3), no
# associative arrays, and no process substitution, because some sandboxed
# environments deny /dev/fd. It needs whatever `make check` needs.
#
# USAGE
#
#   tests/check-parallel.sh [--jobs N] [--inner-jobs N] [--full] [--list]
#                           [--self-test]
#
#   --jobs       concurrent targets; default 4. Capped at the number of targets.
#   --inner-jobs fixtures in flight inside each target; default 1, meaning each
#                runner takes its serial path. The two layers multiply, so the
#                process budget is --jobs x --inner-jobs.
#   --full       dispatch every target even on a docs-only change; `make check
#                FULL=1`. Without it, a working tree whose change since the
#                merge base with origin/main is docs-only dispatches only the
#                Makefile's DOCS_ONLY_TARGETS.
#   --list       print the full target list, before any docs-only scoping,
#                and exit.
#   --self-test  run the negative controls: the static contract between the
#                serial and parallel paths, accounting, failure, biber cache
#                isolation, biber extraction, docs-only scoping, and leftover
#                filters. It compiles nothing and needs neither TeX nor biber;
#                `make lint` runs it.
#
# Output lands in build/check-parallel/, which is gitignored and removed by
# `make clean`. Each target's full stdout and stderr is kept there as
# NN-<target>.log whether it passed or failed.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"

jobs=4
mode=run
# 1 when FULL=1 forces every target whatever the change touches.
full=0

# Fixtures in flight inside each dispatched target. The two layers multiply:
# `make check JOBS=4` puts JOBS=4 in MAKEFLAGS, and every dispatched `make smoke`
# would inherit it. So each target is given an explicit JOBS, and the product
# stays at `jobs` until someone raises it on purpose.
inner_jobs=1

die() {
  printf 'check-parallel: %s\n' "$*" >&2
  exit 1
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --jobs)
      [ "$#" -ge 2 ] || die "--jobs needs a value"
      jobs="$2"
      shift 2
      ;;
    --jobs=*)
      jobs="${1#--jobs=}"
      shift
      ;;
    --inner-jobs)
      [ "$#" -ge 2 ] || die "--inner-jobs needs a value"
      inner_jobs="$2"
      shift 2
      ;;
    --inner-jobs=*)
      inner_jobs="${1#--inner-jobs=}"
      shift
      ;;
    --full|--full=1)
      full=1
      shift
      ;;
    --full=*)
      # Only the documented spelling: FULL=0 or FULL=yes would otherwise read as a
      # request nobody made.
      die "FULL takes 1, got: ${1#--full=}"
      ;;
    --list)
      mode=list
      shift
      ;;
    --self-test)
      mode=self-test
      shift
      ;;
    -h|--help)
      # The header, to wherever it ends.
      awk 'NR == 1 { next }
           /^#/    { sub(/^# ?/, ""); print; next }
                   { exit }' "$0"
      exit 0
      ;;
    *)
      # An unrecognized option is rejected: a typo that became "run with the
      # defaults" would report a clean run of something else.
      die "unrecognized option: $1"
      ;;
  esac
done

case "$jobs" in
  ''|*[!0-9]*) die "--jobs takes a positive integer, got: $jobs" ;;
esac
[ "$jobs" -ge 1 ] || die "--jobs takes a positive integer, got: $jobs"

case "$inner_jobs" in
  ''|*[!0-9]*) die "--inner-jobs takes a positive integer, got: $inner_jobs" ;;
esac
[ "$inner_jobs" -ge 1 ] \
  || die "--inner-jobs takes a positive integer, got: $inner_jobs"

# --------------------------------------------------------------------------
# The target list, read from the Makefile's CHECK_TARGETS so that this script and
# `check-serial` cannot dispatch different sets.

scratch="$root/build/check-parallel"
[ "$mode" = "self-test" ] && scratch="$root/build/check-parallel-selftest"

targets=()

read_targets() {
  if ! (cd "$root" && make --no-print-directory check-targets) \
       > "$scratch/targets.txt" 2> "$scratch/targets.err"; then
    printf 'check-parallel: `make check-targets` failed:\n' >&2
    sed 's/^/  /' "$scratch/targets.err" >&2
    return 1
  fi
  local line
  while IFS= read -r line; do
    # Guard against a target name with whitespace in it, which would make the
    # dispatch loop below silently run something other than one target.
    case "$line" in
      '') continue ;;
      *[[:space:]]*)
        printf 'check-parallel: target name contains whitespace: %s\n' "$line" >&2
        return 1
        ;;
    esac
    targets+=("$line")
  done < "$scratch/targets.txt"
  if [ "${#targets[@]}" -eq 0 ]; then
    printf 'check-parallel: `make check-targets` named no targets\n' >&2
    return 1
  fi
  return 0
}

# --------------------------------------------------------------------------
# Docs-only scoping.
#
# The path list and the git commands that collect the change live in
# tests/lib/docs-only.sh, which CI's `changes` job calls too. Narrowing is
# fail-safe: every classifier status but 0 dispatches every target. A scoped run
# says so before dispatch and in its closing line, so its transcript cannot pass
# for a full one.

classifier="$here/lib/docs-only.sh"
docs_targets=()
total_targets=0
# full | docs-only | unclassified | forced
scope=full

read_docs_targets() {
  docs_targets=()
  if ! (cd "$root" && make --no-print-directory check-docs-only-targets) \
       > "$scratch/docs-targets.txt" 2> "$scratch/docs-targets.err"; then
    return 1
  fi
  local line
  while IFS= read -r line; do
    case "$line" in
      '') continue ;;
      *[[:space:]]*) return 1 ;;
    esac
    docs_targets+=("$line")
  done < "$scratch/docs-targets.txt"
  return 0
}

# Sets `scope`. The classifier's listing and reason land in the scratch
# directory, where the run's report reads them.
classify_change() {
  local status
  if [ "$full" -eq 1 ]; then
    scope=forced
    return 0
  fi
  (cd "$root" && "$classifier" --worktree) \
    > "$scratch/change.txt" 2> "$scratch/change.err"
  status="$?"
  case "$status" in
    0) scope=docs-only ;;
    1) scope=full ;;
    *) scope=unclassified ;;
  esac
  return 0
}

# Narrows `targets` only on a docs-only verdict.
scope_targets() {
  total_targets="${#targets[@]}"
  if [ "$scope" = docs-only ]; then
    targets=(${docs_targets[@]+"${docs_targets[@]}"})
  fi
}

report_scope() {
  case "$scope" in
    forced)
      printf 'scope: FULL=1, so every target runs whatever the change touches\n' ;;
    full)
      printf 'scope: the change since the merge base with origin/main is not\n'
      printf '       docs-only, so every target runs\n'
      sed 's/^docs-only: /       /' "$scratch/change.err" ;;
    unclassified)
      printf 'scope: the change could not be classified, so every target runs\n'
      sed 's/^docs-only: /       /' "$scratch/change.err" ;;
    docs-only)
      printf 'scope: DOCS-ONLY change since the merge base with origin/main;\n'
      printf '       only %s run, NOT a full run (FULL=1 runs every target)\n' \
        "${targets[*]}"
      printf '       changed:\n'
      sed 's/^/         /' "$scratch/change.txt" ;;
  esac
}

# One line naming the LuaLaTeX engine and the TeX Live it came from, so that a
# local result can be set beside a CI one. The banner is assigned before it is
# printed, so a missing lualatex is reported as such, and `sed -n` reads to the
# end instead of closing the pipe early.
report_toolchain() {
  local banner first
  if banner="$(lualatex --version 2>/dev/null)"; then
    first="$(printf '%s\n' "$banner" | sed -n '1p')"
    printf 'toolchain: %s\n' "${first#This is }"
  else
    printf 'toolchain: lualatex NOT FOUND on PATH\n'
  fi
}

closing_line() {
  if [ "$scope" = docs-only ]; then
    printf '\nDocs-only targets passed: %d of %d (%s), NOT a full run;\n' \
      "${#targets[@]}" "$total_targets" "${targets[*]-}"
    printf '`make check FULL=1` runs every target.\n'
  else
    printf '\nAll suites passed.\n'
  fi
}

# --------------------------------------------------------------------------
# Dispatch and collect.
#
# The throttle, the nested subshell, the ordered replay, and the accounting
# assertion live in tests/lib/fanout.sh. What stays here is specific to
# dispatching targets.
#
# Split in two so that --self-test can drive the collector over a batch whose
# outcomes it chose. batch_names/batch_cmds are the input; the collector reads
# only the result files on disk, which is what makes "a worker left no result"
# a state it can observe.

# shellcheck source=tests/lib/fanout.sh
. "$here/lib/fanout.sh"

batch_names=()
batch_cmds=()

# The command one target is dispatched with. A function, so that --self-test
# runs the command `check` runs rather than a copy of it.
#
# JOBS, FIXTURE, and TEST are always passed explicitly, because a command-line
# variable outranks one in MAKEFLAGS or the environment. Otherwise a filter left
# in either would reach every suite, and a partial run would still end "All
# suites passed."
dispatch_cmd() { # <target>
  printf 'make JOBS=%s FIXTURE= TEST= %s' "$inner_jobs" "$1"
}

slot_for() { fanout_slot "$1" "$2"; }

run_batch() {
  local n i slot
  n="${#batch_names[@]}"
  fanout_reset
  for (( i = 0; i < n; i++ )); do
    # The `cd` is inside the unit so that a failed one fails that single worker
    # instead of the whole run.
    fanout_add "${batch_names[$i]}" \
      "cd '$root' || exit 127; ${batch_cmds[$i]}" || return 1
  done
  # Each worker gets its own biber cache; see "Biber cache isolation" below.
  # fanout_run applies this only where the directory exists, so --self-test need
  # not prepare any.
  fanout_par_root="$par_root"
  fanout_verbose=1
  fanout_run "$jobs" "$scratch"
  # Those caches are now dead weight, about 200 MB each. Freed here rather than
  # inside each worker, so that the sweep runs after every status write and also
  # clears a dead worker's cache.
  for (( i = 0; i < n; i++ )); do
    slot="$(fanout_slot "$i" "${batch_names[$i]}")"
    rm -rf "${par_root:?}/$slot"
  done
}

# Replays every target's captured output in the Makefile's order, then the
# summary, then the two verdicts. Returns 0 only when every dispatched target
# left a result and every result is 0.
collect_batch() {
  local n i
  n="${#batch_names[@]}"

  fanout_gather "$scratch"

  printf '\n'
  fanout_replay "$scratch" banner

  printf '===== summary =====\n'
  for (( i = 0; i < n; i++ )); do
    printf '  %-22s %-12s %ss\n' \
      "${batch_names[$i]}" "${fanout_states[$i]}" "${fanout_times[$i]}"
  done
  printf '  logs: %s/NN-<target>.log\n' "$scratch"

  # Its own verdict, because "nothing failed" and "everything ran" are different
  # claims.
  fanout_account targets || return 1

  if [ "$fanout_failed" -ne 0 ]; then
    printf '\nFAILED: %d of %d targets failed:\n' "$fanout_failed" "$n"
    for (( i = 0; i < n; i++ )); do
      case "${fanout_states[$i]}" in
        FAILED*) printf '  - %s (%s)\n' \
          "${batch_names[$i]}" "${fanout_states[$i]}" ;;
      esac
    done
    return 1
  fi

  return 0
}

# --------------------------------------------------------------------------
# Font-cache warming. The build and its nullfont check live in
# tests/lib/fanout.sh.
warm_font_cache() { fanout_warm_fonts "$scratch"; }

# --------------------------------------------------------------------------
# Biber cache isolation.
#
# biber is a PAR-packed universal binary, and on macOS every invocation, not only
# the first, re-extracts its native slice with `lipo` into
# <PAR_TMPDIR>/par-<user>/cache-<hash>/thin/biber. Two biber processes pointed at
# one cache truncate each other's binary, and the loser reports
#
#   lipo: can't move temporary file: …/thin/biber to …/thin/biber.lipo
#   biber: extracting arm64 binary with lipo failed (wstatus=256)
#
# or `cannot execute thin binary (errno=8)`. Four dispatched targets invoke
# biber: bibliography-test, links, tagging, and example-test. Under fan-out a
# different pair of them fails each run, which reads as a flaky fixture.
#
# Warming one shared cache does not help, because the rewrite happens on every
# run. So each worker gets its own PAR_TMPDIR, created before dispatch, so that a
# filesystem that cannot hold them stops the run with one message.

par_root="$scratch/par"

# One per dispatched target, named for the slot so a stray cache is attributable.
# Each one a biber target uses costs about 200 MB while the run is in flight; the
# whole tree is removed when the run ends.
prepare_par_caches() {
  local n i dir
  n="${#batch_names[@]}"
  for (( i = 0; i < n; i++ )); do
    dir="$par_root/$(slot_for "$i" "${batch_names[$i]}")"
    if ! mkdir -p "$dir"; then
      printf 'check-parallel: cannot create the per-worker biber cache\n' >&2
      printf '%s\n' "  $dir" >&2
      printf 'Without one cache per worker the four biber targets corrupt\n' >&2
      printf "each other's unpacked binary. Nothing was dispatched.\n" >&2
      return 1
    fi
  done
  printf '  biber caches isolated (one per worker, under %s)\n' "$par_root"
  return 0
}

# The verdict on one extraction, split from the invocation below so --self-test
# can drive it on a machine with no biber.
biber_extract_verdict() { # <exit status> <log file>
  local status="$1" log="$2"
  [ -f "$log" ] || return 1
  # Checked before the exit status: biber can fail to unpack and still exit 0.
  grep 'lipo' "$log" > /dev/null 2>&1 && return 1
  grep 'extracting' "$log" > /dev/null 2>&1 && return 1
  [ "$status" -eq 0 ] || return 1
  # The positive half: the version line prints only once the packed runtime has
  # been unpacked and run.
  grep -i 'biber version' "$log" > /dev/null 2>&1 || return 1
  return 0
}

# The pre-flight check that biber can unpack at all here. A full temporary
# filesystem, a denied cache, or a missing lipo otherwise surfaces as several
# targets failing deep inside latexmk with an error about a thin binary.
probe_biber_extraction() {
  local dir="$par_root/probe"
  local log="$scratch/warm/biber.stdout"
  local status
  mkdir -p "$dir" "$scratch/warm" || return 1

  # Absent biber is not this script's failure to report: the targets that need it
  # say so themselves.
  if ! command -v biber > /dev/null 2>&1; then
    printf '  biber not found; skipping its extraction probe (the targets that\n'
    printf '  need it report that themselves)\n'
    return 0
  fi

  # In a cache of its own, like the workers.
  PAR_TMPDIR="$dir" biber --version > "$log" 2>&1
  status="$?"

  if ! biber_extract_verdict "$status" "$log"; then
    # The probe cache stays in place: its half-unpacked state is the evidence,
    # and the message points at it.
    printf 'check-parallel: biber could not unpack itself (exit %s).\n' \
      "$status" >&2
    printf 'The four targets that need it (bibliography-test, links, tagging,\n' >&2
    printf 'example-test) would fail deep inside latexmk instead. Nothing was\n' >&2
    printf 'dispatched.\n' >&2
    printf 'Probe cache: %s\n' "$dir/par-*" >&2
    printf 'Shared cache used by the serial path: %s\n' "${TMPDIR:-/tmp}/par-*" >&2
    printf 'If the shared one is damaged, drop it and re-extract:\n' >&2
    printf '  rm -rf "${TMPDIR:-/tmp}"/par-*\n' >&2
    printf '  biber --version\n' >&2
    printf 'See %s\n' "$log" >&2
    tail -10 "$log" 2>/dev/null | sed 's/^/  /' >&2
    return 1
  fi

  # About 200 MB, and it has served its purpose.
  rm -rf "$dir"
  printf '  biber unpacks (one probe extraction, in its own cache)\n'
  return 0
}

# --------------------------------------------------------------------------
# --self-test: the negative controls. Each covers a way the machinery above could
# report a clean run without one having happened. None compiles anything.

self_test() {
  local fails=0 rc out

  printf '== static contract: the two paths dispatch one target set ==\n'
  # `check-serial`'s prerequisite list must be the variable, not a copy of it.
  if grep -E '^check-serial:[[:space:]]+\$\(CHECK_TARGETS\)[[:space:]]' \
       "$root/Makefile" > /dev/null 2>&1; then
    printf '  ok: `check-serial` expands $(CHECK_TARGETS)\n'
  else
    printf '  FAIL: Makefile `check-serial:` no longer reads `$(CHECK_TARGETS)`.\n'
    printf '        The serial and parallel paths can now dispatch different\n'
    printf '        target sets, which no run would report.\n'
    fails=$((fails + 1))
  fi

  # And `check` must still reach the suites through this driver. Otherwise it
  # could be repointed at a subset while the assertions about `check-serial` went
  # on passing.
  local gate_recipe
  gate_recipe="$(awk '/^check:/ { found = 1; next }
                      found && /^\t/ { print; next }
                      found { exit }' "$root/Makefile")"
  case "$gate_recipe" in
    *tests/check-parallel.sh*)
      printf '  ok: `check` dispatches through this driver\n' ;;
    *)
      printf '  FAIL: Makefile `check:` no longer runs tests/check-parallel.sh.\n'
      printf '        `check` is meant to be the parallel path (#399); nothing\n'
      printf '        else here would notice it had stopped being one.\n'
      fails=$((fails + 1))
      ;;
  esac

  if read_targets; then
    printf '  ok: `make check-targets` named %d targets\n' "${#targets[@]}"
  else
    printf '  FAIL: could not read the target list\n'
    fails=$((fails + 1))
  fi

  # The dynamic half: what each path would actually dispatch. `make -p` prints
  # make's own expanded rule database, so the serial list is read from make, and
  # `make check-targets` is the command this driver runs to build the parallel
  # one. A `check-targets` recipe rewritten to print a hand-written list would
  # satisfy every static assertion above; only comparing the outcomes catches it.
  local serial_list="$scratch/serial-prereqs.txt"
  local driver_list="$scratch/driver-targets.txt"
  # GNU make 4 also prints check-serial's target-specific variables as
  # `check-serial: override TEST := ` lines; a prerequisite name never holds
  # `=`, so those lines are dropped before the rule line is read.
  (cd "$root" && make -pn check-serial 2>/dev/null) \
    | sed -n '/^check-serial:.*=/d; s/^check-serial:[[:space:]]*//p' \
    | head -1 | tr ' ' '\n' | sed '/^$/d' | sort > "$serial_list"
  printf '%s\n' ${targets[@]+"${targets[@]}"} | sed '/^$/d' | sort > "$driver_list"

  if [ ! -s "$serial_list" ]; then
    printf '  FAIL: could not read `check-serial` prerequisites from make.\n'
    printf '        `make -pn check-serial` printed no `check-serial:` rule, so\n'
    printf '        the two dispatch paths were never compared. If make prints\n'
    printf '        its database differently here, repair this control rather\n'
    printf '        than dropping it: it is the only one that covers `check`.\n'
    fails=$((fails + 1))
  elif cmp -s "$serial_list" "$driver_list"; then
    printf '  ok: both paths would dispatch the same %d targets\n' \
      "${#targets[@]}"
  else
    printf '  FAIL: the serial and parallel paths would dispatch different sets.\n'
    printf '        `make check-serial` against what this driver was handed:\n'
    diff "$serial_list" "$driver_list" 2>/dev/null | sed 's/^/          /'
    fails=$((fails + 1))
  fi

  # Every dispatched name must be .PHONY, or a same-named file in the tree would
  # make `make <target>` a no-op that exits 0 — a hollow pass.
  local phony_line phony_names=() name candidate found
  phony_line="$(sed -n 's/^\.PHONY:[[:space:]]*//p' "$root/Makefile" | tr '\n' ' ')"
  for candidate in $phony_line; do phony_names+=("$candidate"); done
  for name in ${targets[@]+"${targets[@]}"}; do
    found=0
    for candidate in ${phony_names[@]+"${phony_names[@]}"}; do
      [ "$candidate" = "$name" ] && found=1 && break
    done
    if [ "$found" -eq 0 ]; then
      printf '  FAIL: dispatched target `%s` is not declared .PHONY\n' "$name"
      fails=$((fails + 1))
    fi
  done
  [ "$fails" -eq 0 ] && printf '  ok: every dispatched target is .PHONY\n'

  printf '\n== control 1: a batch in which everything succeeds must pass ==\n'
  batch_names=(alpha beta gamma)
  batch_cmds=("printf 'alpha ran\\n'" "printf 'beta ran\\n'" "printf 'gamma ran\\n'")
  run_batch > "$scratch/c1.dispatch" 2>&1
  out="$scratch/c1.collect"
  collect_batch > "$out" 2>&1
  rc="$?"
  if [ "$rc" -eq 0 ] && grep 'dispatched 3, completed 3' "$out" > /dev/null 2>&1; then
    printf '  ok: clean batch passes and accounts for all three\n'
  else
    printf '  FAIL: a clean batch did not pass cleanly (rc=%s); see %s\n' "$rc" "$out"
    fails=$((fails + 1))
  fi

  printf '\n== control 2: one failing member must fail the run, by name ==\n'
  rm -f "$scratch"/*.status "$scratch"/*.log
  batch_names=(alpha beta gamma)
  batch_cmds=("printf 'alpha ran\\n'" "printf 'beta broke\\n'; exit 3" "printf 'gamma ran\\n'")
  run_batch > "$scratch/c2.dispatch" 2>&1
  out="$scratch/c2.collect"
  collect_batch > "$out" 2>&1
  rc="$?"
  if [ "$rc" -ne 0 ] \
     && grep 'FAILED: 1 of 3 targets failed' "$out" > /dev/null 2>&1 \
     && grep -- '- beta (FAILED(3))' "$out" > /dev/null 2>&1 \
     && grep 'beta broke' "$out" > /dev/null 2>&1; then
    printf '  ok: the failure is fatal, named, and its output replayed\n'
  else
    printf '  FAIL: a failing member did not fail the run by name (rc=%s); see %s\n' \
      "$rc" "$out"
    fails=$((fails + 1))
  fi

  printf '\n== control 3: a worker that leaves no result must fail the run ==\n'
  # The one failure parallelism adds that no suite can report: the worker never
  # ran the suite. Removing the result file is the state a killed worker leaves
  # behind.
  rm -f "$scratch"/*.status "$scratch"/*.log
  batch_names=(alpha beta gamma)
  batch_cmds=("printf 'alpha ran\\n'" "printf 'beta ran\\n'" "printf 'gamma ran\\n'")
  run_batch > "$scratch/c3.dispatch" 2>&1
  rm -f "$scratch/$(slot_for 1 beta).status"
  out="$scratch/c3.collect"
  collect_batch > "$out" 2>&1
  rc="$?"
  if [ "$rc" -ne 0 ] \
     && grep 'ACCOUNTING FAILURE: 1 of 3' "$out" > /dev/null 2>&1 \
     && grep 'dispatched 3, completed 2' "$out" > /dev/null 2>&1; then
    printf '  ok: the missing result is caught, counted, and fatal\n'
  else
    printf '  FAIL: a vanished worker was not caught (rc=%s); see %s\n' "$rc" "$out"
    fails=$((fails + 1))
  fi

  printf '\n== control 4: every worker must get its own biber cache ==\n'
  # The workers are asked what they were given. No biber here: the assertion is
  # about the environment the dispatcher hands out.
  rm -f "$scratch"/*.status "$scratch"/*.log
  batch_names=(alpha beta gamma)
  batch_cmds=('printf "%s\n" "$PAR_TMPDIR"' 'printf "%s\n" "$PAR_TMPDIR"' \
              'printf "%s\n" "$PAR_TMPDIR"')
  if prepare_par_caches > "$scratch/c4.prepare" 2>&1; then
    run_batch > "$scratch/c4.dispatch" 2>&1
    local reported="$scratch/c4.caches" total distinct
    cat "$scratch/$(slot_for 0 alpha).log" "$scratch/$(slot_for 1 beta).log" \
        "$scratch/$(slot_for 2 gamma).log" 2>/dev/null | grep . > "$reported"
    total="$(grep -c . "$reported")"
    # guard-ok: asserted `-eq 3` below against a fixed expected value, so any
    # miscount — including a zero from a pipeline that failed — fails control 4.
    distinct="$(sort -u "$reported" | grep -c .)"
    if [ "$total" -eq 3 ] && [ "$distinct" -eq 3 ]; then
      printf '  ok: three workers, three distinct PAR_TMPDIR values\n'
    else
      printf '  FAIL: %s worker(s) reported a cache, %s of them distinct;\n' \
        "$total" "$distinct"
      printf '        expected 3 and 3. Sharing one cache is the race itself.\n'
      fails=$((fails + 1))
    fi
  else
    printf '  FAIL: could not prepare the per-worker caches; see %s\n' \
      "$scratch/c4.prepare"
    fails=$((fails + 1))
  fi

  printf '\n== control 5: a biber extraction that unpacked nothing must refuse ==\n'
  # Driven over synthetic logs, so it runs where there is no biber. The second
  # case is the substantive one: the extraction can fail while the invocation
  # still exits 0.
  local cold="$scratch/biber-cold.log" warm="$scratch/biber-warm.log"
  {
    printf "lipo: can't move temporary file: "
    printf '/tmp/par-501/cache-0123456789/thin/biber\n'
    printf 'biber: extracting arm64 binary with lipo failed (wstatus=256)\n'
  } > "$cold"
  printf 'biber version: 2.21\n' > "$warm"
  # One log per half of the verdict: only the marker greps reject the first,
  # and only the positive version check rejects the second.
  local marked="$scratch/biber-marked.log" silent="$scratch/biber-silent.log"
  cat "$cold" "$warm" > "$marked"
  : > "$silent"

  if biber_extract_verdict 2 "$cold"; then
    printf '  FAIL: a failed extraction was accepted\n'
    fails=$((fails + 1))
  elif biber_extract_verdict 0 "$cold"; then
    printf '  FAIL: a failed extraction that exited 0 was accepted; the status\n'
    printf '        is not the proof, the log is.\n'
    fails=$((fails + 1))
  elif biber_extract_verdict 0 "$marked"; then
    printf '  FAIL: a log with failure markers was accepted because it also\n'
    printf '        holds a version line\n'
    fails=$((fails + 1))
  elif biber_extract_verdict 0 "$silent"; then
    printf '  FAIL: an empty log was accepted because biber exited 0\n'
    fails=$((fails + 1))
  elif biber_extract_verdict 0 "$scratch/biber-absent.log"; then
    printf '  FAIL: a missing log was accepted\n'
    fails=$((fails + 1))
  elif ! biber_extract_verdict 0 "$warm"; then
    printf '  FAIL: a genuine extraction was rejected\n'
    fails=$((fails + 1))
  else
    printf '  ok: refused on failure, on a zero-exit failure, on markers beside a\n'
    printf '      version line, on an empty log, and on no log;\n'
    printf '      accepted only a proven extraction\n'
  fi

  printf '\n== control 6: only a docs-only change narrows check (#603) ==\n'
  # The scoped path is the one way this driver can dispatch fewer targets than
  # `make check-serial`. So the narrowing is pinned from both sides: what it
  # narrows to, and that nothing but a docs-only verdict, with no override,
  # narrows at all.
  #
  # Static half: the subset is read from make, as the full list is.
  local full_list=() t d in_full pos last_pos subset_ok=1
  full_list=(${targets[@]+"${targets[@]}"})
  if ! read_docs_targets; then
    printf '  FAIL: could not read the docs-only target list from make\n'
    fails=$((fails + 1))
    subset_ok=0
  elif [ "${#docs_targets[@]}" -eq 0 ]; then
    printf '  FAIL: `make check-docs-only-targets` named no targets\n'
    fails=$((fails + 1))
    subset_ok=0
  else
    # Every docs-only target is one of `check`'s, in the same order, so the
    # scoped replay reads in the order a full one does; and `lint` is among
    # them, because it is the suite that reads the files a docs change edits.
    last_pos=-1
    for d in "${docs_targets[@]}"; do
      in_full=0
      pos=0
      for t in ${full_list[@]+"${full_list[@]}"}; do
        if [ "$t" = "$d" ]; then in_full=1; break; fi
        pos=$((pos + 1))
      done
      if [ "$in_full" -eq 0 ]; then
        printf '  FAIL: docs-only target `%s` is not in CHECK_TARGETS\n' "$d"
        subset_ok=0
      elif [ "$pos" -le "$last_pos" ]; then
        printf '  FAIL: docs-only target `%s` is out of CHECK_TARGETS order\n' "$d"
        subset_ok=0
      fi
      last_pos="$pos"
    done
    case " ${docs_targets[*]} " in
      *' lint '*) ;;
      *) printf '  FAIL: `lint` is not a docs-only target\n'; subset_ok=0 ;;
    esac
    if [ "${#docs_targets[@]}" -ge "${#full_list[@]}" ]; then
      printf '  FAIL: the docs-only list is not smaller than CHECK_TARGETS\n'
      subset_ok=0
    fi
    if [ "$subset_ok" -eq 1 ]; then
      printf '  ok: docs-only targets (%s) are an ordered subset with lint\n' \
        "${docs_targets[*]}"
    else
      fails=$((fails + 1))
    fi
  fi

  case "$gate_recipe" in
    *--full*)
      printf '  ok: `check` passes FULL through to this driver\n' ;;
    *)
      printf '  FAIL: Makefile `check:` does not pass FULL to the driver, so the\n'
      printf '        override cannot force a full run.\n'
      fails=$((fails + 1))
      ;;
  esac

  # Dynamic half: stub classifiers exiting with each status, and a missing one,
  # each driving the same two functions the real run calls.
  local stub saved_classifier="$classifier" status want got
  for status in 0 1 2 7 missing; do
    stub="$scratch/classifier-$status"
    if [ "$status" != missing ]; then
      printf '#!/bin/sh\nexit %s\n' "$status" > "$stub"
      chmod +x "$stub"
    fi
    classifier="$stub"
    targets=(${full_list[@]+"${full_list[@]}"})
    full=0
    classify_change > /dev/null 2>&1
    scope_targets
    if [ "$status" = 0 ]; then
      want="${docs_targets[*]-}"
    else
      want="${full_list[*]-}"
    fi
    got="${targets[*]-}"
    if [ "$subset_ok" -eq 1 ] && [ "$got" = "$want" ]; then
      printf '  ok: classifier exit %s dispatches %d of %d\n' \
        "$status" "${#targets[@]}" "${#full_list[@]}"
    else
      printf '  FAIL: classifier exit %s dispatched [%s]; expected [%s]\n' \
        "$status" "$got" "$want"
      fails=$((fails + 1))
    fi
  done

  # The override outranks a docs-only verdict.
  classifier="$scratch/classifier-0"
  targets=(${full_list[@]+"${full_list[@]}"})
  full=1
  classify_change > /dev/null 2>&1
  scope_targets
  if [ "${targets[*]-}" = "${full_list[*]-}" ] && [ "$scope" = forced ]; then
    printf '  ok: FULL=1 dispatches all %d on a docs-only change\n' \
      "${#full_list[@]}"
  else
    printf '  FAIL: FULL=1 on a docs-only change dispatched [%s]\n' \
      "${targets[*]-}"
    fails=$((fails + 1))
  fi

  # A scoped run's closing line says so, and a full one's does not, so a
  # scoped transcript cannot be pasted into a PR as a full run.
  full=0
  scope=docs-only
  out="$(closing_line)"
  case "$out" in
    *'NOT a full run'*)
      printf '  ok: a scoped run closes with NOT a full run\n' ;;
    *)
      printf '  FAIL: a scoped run closed with: %s\n' "$out"
      fails=$((fails + 1)) ;;
  esac
  scope=full
  out="$(closing_line)"
  case "$out" in
    *'All suites passed.'*)
      case "$out" in
        *'NOT a full run'*)
          printf '  FAIL: a full run closed with: %s\n' "$out"
          fails=$((fails + 1)) ;;
        *) printf '  ok: a full run closes with All suites passed.\n' ;;
      esac ;;
    *)
      printf '  FAIL: a full run closed with: %s\n' "$out"
      fails=$((fails + 1)) ;;
  esac
  classifier="$saved_classifier"
  targets=(${full_list[@]+"${full_list[@]}"})

  printf '\n== control 7: a leftover TEST or FIXTURE never narrows check (#692) ==\n'
  # A TEST or FIXTURE left in the shell, or typed on `make check`'s command line,
  # must reach no sub-suite. The runners read the filters only as arguments make
  # expands, so a dry run shows what each would receive: a sentinel filter must
  # appear in none of it.
  #
  # Each probe clears the filters and MAKEFLAGS first, so a lint run that is
  # itself inside a filtered make tests these routes and not that one.
  local sentinel=cdossier-leftover-filter-692 probe route leak=0 probe_ok=1
  probe="$scratch/c7.serial"
  : > "$probe"
  for route in command-line environment; do
    (
      cd "$root" || exit 1
      unset MAKEFLAGS MFLAGS MAKELEVEL FIXTURE TEST
      if [ "$route" = command-line ]; then
        make -n --no-print-directory check-serial \
          FIXTURE="$sentinel" TEST="$sentinel"
      else
        FIXTURE="$sentinel" TEST="$sentinel" \
          make -n --no-print-directory check-serial
      fi
    ) >> "$probe" 2>&1 || probe_ok=0
  done
  # The parallel path: the exact command each target is dispatched with, under
  # what `make check FIXTURE=... TEST=...` hands this driver — the filters in
  # the environment and in MAKEFLAGS, in the form GNU make writes it. The `n`
  # there makes each dispatched make a dry run without changing its command.
  probe="$scratch/c7.parallel"
  : > "$probe"
  for t in ${full_list[@]+"${full_list[@]}"}; do
    (
      cd "$root" || exit 1
      unset MFLAGS MAKELEVEL
      export FIXTURE="$sentinel" TEST="$sentinel"
      export MAKEFLAGS="n --no-print-directory -- TEST=$sentinel FIXTURE=$sentinel"
      eval "$(dispatch_cmd "$t")"
    ) >> "$probe" 2>&1 || probe_ok=0
  done
  for probe in "$scratch/c7.serial" "$scratch/c7.parallel"; do
    route="${probe##*.}"
    # Not vacuous: the dry run must have printed the filtered suites' commands.
    if [ "$probe_ok" -eq 0 ] \
       || ! grep 'l3build check' "$probe" > /dev/null 2>&1 \
       || ! grep 'tests/smoke/run.sh' "$probe" > /dev/null 2>&1; then
      printf '  FAIL: the %s dry run did not print the sub-suites; see %s\n' \
        "$route" "$probe"
      leak=1
    elif grep "$sentinel" "$probe" > /dev/null 2>&1; then
      printf '  FAIL: a leftover filter reaches the %s path of check:\n' "$route"
      grep "$sentinel" "$probe" | sed 's/^/          /'
      leak=1
    else
      printf '  ok: no filter reaches a sub-suite on the %s path\n' "$route"
    fi
  done
  [ "$leak" -eq 0 ] || fails=$((fails + 1))

  printf '\n'
  if [ "$fails" -ne 0 ]; then
    printf 'check-parallel --self-test: %d control(s) FAILED.\n' "$fails"
    return 1
  fi
  printf 'check-parallel --self-test: all controls passed.\n'
  return 0
}

# --------------------------------------------------------------------------
# Entry points.

rm -rf "$scratch"
mkdir -p "$scratch" || die "cannot create $scratch"

case "$mode" in
  self-test)
    self_test
    exit "$?"
    ;;
  list)
    read_targets || exit 1
    printf '%s\n' ${targets[@]+"${targets[@]}"}
    exit 0
    ;;
esac

read_targets || exit 1

# A docs-only target list make cannot print leaves nothing to narrow to, so the
# run stays full rather than failing or guessing one.
if [ "$full" -eq 0 ] \
   && { ! read_docs_targets || [ "${#docs_targets[@]}" -eq 0 ]; }; then
  scope=unclassified
  printf 'docs-only: `make check-docs-only-targets` named no targets\n' \
    > "$scratch/change.err"
else
  classify_change
fi
scope_targets
report_scope
report_toolchain
printf '\n'

if [ "$jobs" -gt "${#targets[@]}" ]; then
  jobs="${#targets[@]}"
fi

printf 'check-parallel: %d targets, %d at a time\n' "${#targets[@]}" "$jobs"
if [ "$inner_jobs" -gt 1 ]; then
  printf 'fixture fan-out inside each target: %d (process budget: %d x %d = %d)\n' \
    "$inner_jobs" "$jobs" "$inner_jobs" "$((jobs * inner_jobs))"
fi
if [ "$scope" = docs-only ]; then
  printf '(scoped to a docs-only change; `make check FULL=1` runs all %d)\n\n' \
    "$total_targets"
else
  printf '(the full run; `make check-serial` runs the same targets one at a time)\n\n'
fi

batch_names=(${targets[@]+"${targets[@]}"})
batch_cmds=()
for target in ${targets[@]+"${targets[@]}"}; do
  batch_cmds+=("$(dispatch_cmd "$target")")
done

# The two tool proofs guard LuaLaTeX and biber runs. DOCS_ONLY_TARGETS has
# neither, by the condition the Makefile sets on it, so a scoped run skips them.
if [ "$scope" != docs-only ]; then
  warm_font_cache || exit 1
fi
prepare_par_caches || exit 1
if [ "$scope" != docs-only ]; then
  probe_biber_extraction || exit 1
fi
printf '\n'

started="$SECONDS"

run_batch
collect_batch
verdict="$?"

# Drop the per-worker biber caches, about 200 MB each, whichever way the run
# went. The logs are the evidence worth keeping.
rm -rf "$par_root"

printf '\n  wall clock: %ss\n' "$((SECONDS - started))"

if [ "$verdict" -ne 0 ]; then
  exit 1
fi

closing_line
