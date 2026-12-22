#!/usr/bin/env bash
# text.sh — extracted-text guards that distinguish three states, not two.
#
# A library, sourced rather than executed. Every runner that asserts something
# about a PDF's extracted text captures the text here and asks here whether a
# string is in it.
#
# THE CONTRACT
#
#   0  present   the needle occurs in the text
#   1  absent    it does not
#   2  unknown   the question could not be answered, and no verdict is available
#
# A caller MUST treat 2 as a failure of its own, naming that the check could not
# run. Callers do that through a per-runner wrapper, because what a runner does
# with a failure differs per runner.
#
# WHY NOT A PIPELINE
#
# `printf '%s\n' "$text" | grep -Fq "$needle"` returns non-zero for any reason,
# not only "no match". Under load it reported present text as missing (#398), and
# in an inverted test the same status hides a real violation. So:
#
#   1. The match runs in the shell. `case` with a quoted expansion matches the
#      needle literally, as `grep -F` does, and forks nothing.
#   2. A capture that failed is the CDTEXT_UNAVAILABLE sentinel, and every
#      predicate below answers 2 for it.
#
# The regex predicates still need grep. They use a here-string rather than a pipe
# and read grep's status three ways: 0 found, 1 absent, anything else could not
# be checked.
#
# Runs under macOS /bin/bash 3.2 as well as modern bash: no arrays, no namerefs,
# no process substitution. The controls live in tests/lint/run-text-guards.sh.

# The value a capture takes when the extraction could not be performed. No
# document can contain it, and a value is the only channel a `$(...)` capture
# has.
CDTEXT_UNAVAILABLE='@@cdossier:text-unavailable@@'

# text_is_unavailable <text>
#
# 0 when the capture failed. Callers rarely need this: the predicates below
# already answer 2 for such a text.
text_is_unavailable() {
  case "$1" in
    *"$CDTEXT_UNAVAILABLE"*) return 0 ;;
    *) return 1 ;;
  esac
}

# text_contains <text> <needle>
#
# Substring match, `grep -F` semantics. The quoting in the `case` patterns below
# is what makes the needle literal; without it a needle that holds *, ?, [ or \
# turns into a glob.
#
# An empty needle is answered 2, not 0: it matches every text, so a guard with an
# unset label would assert nothing and pass.
text_contains() {
  [ "$#" -eq 2 ] || return 2
  [ -n "$2" ] || return 2
  text_is_unavailable "$1" && return 2
  case "$1" in
    *"$2"*) return 0 ;;
    *) return 1 ;;
  esac
}

# text_contains_line <text> <line>
#
# Whole-line match, `grep -Fqx` semantics. The text is wrapped in newlines so
# that its first and last lines are reachable by the same pattern as the ones
# between them.
text_contains_line() {
  [ "$#" -eq 2 ] || return 2
  [ -n "$2" ] || return 2
  text_is_unavailable "$1" && return 2
  local nl='
'
  case "$nl$1$nl" in
    *"$nl$2$nl"*) return 0 ;;
    *) return 1 ;;
  esac
}

# text_matches <text> <ere>
#
# `grep -Eq` semantics. The here-string is the point: with a pipe, grep's early
# exit under `-q` hands the producer a SIGPIPE, and `pipefail` reports the
# resulting status as "no match". grep answers 1 for "no match" and 2 or more for
# "I could not do this", and only the first is a verdict about the text.
text_matches() {
  [ "$#" -eq 2 ] || return 2
  [ -n "$2" ] || return 2
  text_is_unavailable "$1" && return 2
  local rc
  grep -Eq -- "$2" <<< "$1"
  rc="$?"
  [ "$rc" -le 1 ] && return "$rc"
  return 2
}

# text_count_lines <text> <needle>
#
# Prints the number of lines containing <needle>, `grep -Fc` semantics, and
# returns 0. Prints nothing and returns 2 when the count cannot be taken.
#
# A count needs the third state more than a predicate does, because `0` is its
# commonest passing answer: `printf … | grep -Fc "$needle" || true` over text
# that was never extracted also yields `0`. Where an independent expected value
# exists, compare against it, as tests/layout/run.sh's page-fill parse does.
text_count_lines() {
  [ "$#" -eq 2 ] || return 2
  [ -n "$2" ] || return 2
  text_is_unavailable "$1" && return 2
  local count=0 line
  while IFS= read -r line; do
    case "$line" in
      *"$2"*) count=$((count + 1)) ;;
    esac
  done <<< "$1"
  printf '%s\n' "$count"
  return 0
}

# text_count_matches <text> <ere>
#
# text_count_lines for a regular expression. Same contract. `grep -c` answers 1
# when the count is 0, which is a verdict about the text, so only 2 and above
# mean the count could not be taken.
text_count_matches() {
  [ "$#" -eq 2 ] || return 2
  [ -n "$2" ] || return 2
  text_is_unavailable "$1" && return 2
  local out rc
  out="$(grep -Ec -- "$2" <<< "$1")"
  rc="$?"
  [ "$rc" -le 1 ] || return 2
  case "$out" in
    ''|*[!0-9]*) return 2 ;;
  esac
  printf '%s\n' "$out"
  return 0
}

# text_extract <pdf> [pdftotext option...]
#
# Prints the PDF's extracted text with form feeds removed, or CDTEXT_UNAVAILABLE
# when the extraction could not be performed: no pdftotext, no such file, or a
# non-zero exit.
#
# It always exits 0, because the caller's `$(...)` would discard the status.
# Unavailability travels in the value instead, where the predicates above see
# it.
text_extract() {
  local pdf="$1"
  shift
  local out
  command -v pdftotext > /dev/null 2>&1 || {
    printf '%s\n' "$CDTEXT_UNAVAILABLE"
    return 0
  }
  [ -f "$pdf" ] || {
    printf '%s\n' "$CDTEXT_UNAVAILABLE"
    return 0
  }
  if ! out="$(pdftotext -enc UTF-8 "$@" "$pdf" - 2> /dev/null)"; then
    printf '%s\n' "$CDTEXT_UNAVAILABLE"
    return 0
  fi
  printf '%s\n' "${out//$'\f'/}"
  return 0
}

# text_page <pdf> <page> [pdftotext option...]
#
# text_extract narrowed to one page.
text_page() {
  local pdf="$1" page="$2"
  shift 2
  text_extract "$pdf" -f "$page" -l "$page" "$@"
}

# text_bad_codepoints <text>
#
# Whether the text is valid at all: free of the replacement character U+FFFD and
# of any Private Use Area code point U+E000-U+F8FF, which
# `ARCHITECTURE.md`, "What "ATS-friendly" means, and the layout rules that follow",
# excludes.
#
# A baseline comparison does not cover this: a baseline regenerated over a defect
# blesses the defect. Nor does the log scan: `Missing character` is a font
# coverage warning, and a font that has the glyph but carries a wrong ToUnicode
# entry for it renders a correct page, emits no warning, and still extracts as
# U+FFFD or a PUA code point.
#
# Prints one `line N: U+XXXX` record per occurrence, plus the offending line.
#
# The contract is the file's: 0 found, 1 clean, 2 could not be checked. Note the
# polarity: 0 means the text is BAD, which is why the callers spell the branches
# out rather than using `if`.
#
# The scan is a byte-level UTF-8 decode in awk, not a grep range: ugrep reads
# `[\200-\277]` as the characters U+0080-U+00BF even under LC_ALL=C, so a
# byte-range ERE misses every PUA character.
#
# Both ranges are exactly the three-byte UTF-8 forms with lead byte 0xEE or
# 0xEF. A continuation byte can never hold either value, so scanning every offset
# cannot misread the tail of some other sequence as a lead.
text_bad_codepoints() {
  [ "$#" -eq 1 ] || return 2
  text_is_unavailable "$1" && return 2
  command -v awk > /dev/null 2>&1 || return 2
  local out rc
  out="$(LC_ALL=C awk '
    BEGIN {
      # The decode needs sprintf("%c", n) to yield the single byte n. Some awks
      # encode it as a character under a UTF-8 locale, which would make every
      # comparison below false. Answer "could not check" rather than "clean".
      if (length(sprintf("%c", 238)) != 1) exit 3
      for (i = 128; i < 256; i++) val[sprintf("%c", i)] = i
    }
    {
      n = length($0)
      for (i = 1; i <= n - 2; i++) {
        b1 = val[substr($0, i, 1)]
        if (b1 != 238 && b1 != 239) continue
        b2 = val[substr($0, i + 1, 1)]
        b3 = val[substr($0, i + 2, 1)]
        if (b2 < 128 || b2 > 191 || b3 < 128 || b3 > 191) continue
        cp = (b1 - 224) * 4096 + (b2 - 128) * 64 + (b3 - 128)
        # 57344 = U+E000, 63743 = U+F8FF, 65533 = U+FFFD.
        if ((cp >= 57344 && cp <= 63743) || cp == 65533)
          printf "line %d: U+%04X in: %s\n", FNR, cp, $0
      }
    }
  ' <<< "$1")"
  rc="$?"
  [ "$rc" -eq 0 ] || return 2
  [ -n "$out" ] || return 1
  printf '%s\n' "$out"
  return 0
}
