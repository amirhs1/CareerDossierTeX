#!/usr/bin/env bash
# run-update-baselines.sh — the committed controls for tests/update-baselines.sh.
#
# The script runs in a fake tree: stub runners that record their arguments,
# stub `l3build`, `uname`, `osascript`, and `mutool`, and a PATH that holds
# nothing else but links to the real tools the script needs. So the platform
# each control describes is the one the script sees, whatever the host has, and
# no TeX runs: this sits in the `lint` slot and on the TeX-free CI lint runner.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fails=0
scratch="$root/build/update-baselines-selftest"
rm -rf "$scratch"
tree="$scratch/tree"
bin="$scratch/bin"
mkdir -p "$tree/tests/regression" "$tree/tests/extraction" "$tree/tests/tagging" \
  "$tree/tests/bibliography" "$bin"

cp "$root/tests/update-baselines.sh" "$tree/tests/"

# The real tools the script and the stubs use, and nothing else.
for tool in bash sed grep cat basename dirname; do
  real="$(command -v "$tool")" || { echo "  MISSING tool for the controls: $tool"; exit 1; }
  ln -s "$real" "$bin/$tool"
done

# Every stub appends "<name> <arguments>" to calls.txt.
stub() { # <path> <body>
  {
    printf '#!/usr/bin/env bash\n'
    printf 'printf "%%s %%s\\n" "%s" "$*" >> "$STUB_DIR/calls.txt"\n' "$(basename "$(dirname "$1")")/$(basename "$1")"
    printf '%s\n' "$2"
  } > "$1"
  chmod +x "$1"
}

# A runner stub: --list prints the names the pattern selects, or exits 1 for
# none, as the real runners do; --update exits 1 when STUB_FAIL names it.
runner_stub() { # <suite> <name>...
  local suite="$1"
  shift
  stub "$tree/tests/$suite/run.sh" "names='$*'
if [ \"\$1\" = --list ]; then
  hit=0
  for n in \$names; do
    case \"\$n\" in *\$2*) echo \"\$n\"; hit=1 ;; esac
  done
  [ \"\$hit\" -eq 1 ] || { echo \"NO FIXTURE MATCHES '\$2'\"; exit 1; }
  exit 0
fi
[ \"\${STUB_FAIL:-}\" = $suite ] && exit 1
exit 0"
}

runner_stub extraction resume-a cv-b
runner_stub tagging resume cv
stub "$tree/tests/bibliography/run.sh" 'exit 0'
stub "$bin/l3build" 'exit 0'
stub "$bin/uname" 'echo "$STUB_OS"'

# The committed baselines the fake suites hold.
for f in regression/alpha-one.lvt regression/alpha-one.tlg regression/beta-two.lvt \
         regression/beta-two.tlg extraction/resume-a.expected.txt \
         extraction/resume-a.pdfkit.txt extraction/cv-b.expected.txt \
         extraction/cv-b.pdfkit.txt tagging/resume.expected.txt \
         tagging/resume.mupdf.txt tagging/resume.pdfkit.txt; do
  echo baseline > "$tree/tests/$f"
done

export STUB_DIR="$scratch"

# run <os> <extra tools> <pattern>: runs the script, leaving its output in
# $out, its status in $rc, and its calls in calls.txt.
run() {
  local tool
  rm -f "$scratch/calls.txt" "$bin/osascript" "$bin/mutool" "$bin/l3build.off"
  for tool in $2; do
    stub "$bin/$tool" 'exit 0'
  done
  case " $2 " in
    *" l3build "*) ;;
    *) mv "$bin/l3build" "$bin/l3build.off" ;;
  esac
  out="$(STUB_OS="$1" PATH="$bin" "$bin/bash" "$tree/tests/update-baselines.sh" "$3" 2>&1)"
  rc="$?"
  [ -f "$bin/l3build.off" ] && mv "$bin/l3build.off" "$bin/l3build"
  calls="$(cat "$scratch/calls.txt" 2>/dev/null)"
}

misses=0
expect() { # <want> <got> <what>
  [ "$1" = "$2" ] && return 0
  printf '  FAIL: %s\n    want: %s\n    got:  %s\n' "$3" "$1" "$2"
  misses=$((misses + 1))
}
expect_in() { # <needle> <text> <what>
  case "$2" in
    *"$1"*) return 0 ;;
  esac
  printf '  FAIL: %s\n    missing: %s\n' "$3" "$1"
  misses=$((misses + 1))
}
expect_out() { # <needle> <text> <what>
  case "$2" in
    *"$1"*) printf '  FAIL: %s\n    present: %s\n' "$3" "$1"; misses=$((misses + 1)) ;;
  esac
}
verdict() { # <control> <why it matters>
  if [ "$misses" -eq 0 ]; then
    printf '  ok: %s\n' "$1"
  else
    printf '  FAIL: %s\n        %s\n' "$1" "$2"
    fails=$((fails + 1))
  fi
  misses=0
}

printf '== baseline regeneration (tests/update-baselines.sh) ==\n'

# Control 1: no pattern, no regeneration.
run Darwin "osascript mutool l3build" ""
expect 2 "$rc" "status with no pattern"
expect "" "$calls" "commands run with no pattern"
verdict "an empty pattern regenerates nothing" \
  "A bare 'make update-baselines' would rewrite every baseline at once."

# Control 2: a pattern that selects nothing fails, and updates nothing.
run Darwin "osascript mutool l3build" zzz
expect 1 "$rc" "status for a pattern that selects nothing"
expect_out "--update" "$calls" "an --update run for a pattern that selects nothing"
expect_in "selects no baseline" "$out" "the message for a pattern that selects nothing"
verdict "a pattern that selects nothing fails" \
  "A regeneration of nothing would read as a clean one."

# Control 3: off macOS, without mutool or l3build, the baselines left as
# committed are named, each with its reason, and the rest are regenerated.
run Linux "" resume
expect 0 "$rc" "status on Linux"
expect_in "extraction/run.sh --update resume" "$calls" "the extraction update"
expect_in "tagging/run.sh --update resume" "$calls" "the tagging update"
expect_out "bibliography/run.sh" "$calls" "the bibliography runner, not selected"
expect_in "tests/extraction/resume-a.pdfkit.txt  (PDFKit needs macOS with osascript)" "$out" \
  "the extraction PDFKit baseline in the report"
expect_in "tests/tagging/resume.pdfkit.txt  (PDFKit needs macOS with osascript)" "$out" \
  "the tagging PDFKit baseline in the report"
expect_in "tests/tagging/resume.mupdf.txt  (no mutool)" "$out" "the MuPDF baseline in the report"
expect_out "cv-b.pdfkit.txt" "$out" "a baseline the pattern did not select, in the report"
run Linux "" alpha
expect_in "tests/regression/alpha-one.tlg  (no l3build)" "$out" "a .tlg in the report without l3build"
expect_out "l3build" "$calls" "an l3build call without l3build"
verdict "the baselines this platform cannot write are named" \
  "A run that silently skipped them would leave stale baselines that fail elsewhere."

# Control 4: with every tool, everything selected is regenerated.
run Darwin "osascript mutool l3build" '*'
expect 0 "$rc" "status with every tool"
expect_in "l3build save alpha-one beta-two" "$calls" "the regression save"
expect_in "bibliography/run.sh --update" "$calls" "the bibliography update"
expect_in "Every selected baseline was regenerated" "$out" "the all-regenerated line"
expect_out "NOT REGENERATED" "$out" "a not-regenerated report with every tool"
verdict "with every tool, every selected baseline is regenerated" \
  "The report must not cry wolf on the platform that can do everything."

# Control 5: a runner's failure fails the run, by name.
STUB_FAIL=tagging run Darwin "osascript mutool l3build" resume
expect 1 "$rc" "status when the tagging runner fails"
expect_in "FAILED in: tagging" "$out" "the failed suite named"
verdict "a runner's failure fails the regeneration" \
  "A failed runner may have written nothing, or half its baselines."

printf '\n'
if [ "$fails" -ne 0 ]; then
  printf 'update-baselines: %d control(s) FAILED.\n' "$fails"
  exit 1
fi
printf 'update-baselines: all controls passed.\n'
exit 0
