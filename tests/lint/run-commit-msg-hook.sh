#!/usr/bin/env bash
# run-commit-msg-hook.sh — the commit-msg hook's verdicts (#573, #855)
#
# .githooks/commit-msg checks the trailer block of every commit made in a clone
# that ran `git config core.hooksPath .githooks`: one final block, an
# `Assisted-by:` role from the six fixed roles or the no-AI value
# `Assisted-by: none`, and no AI `Co-authored-by:`. The hook came from the
# maintainer's shared templates, where its full fixture set lives; #855 added
# the `none` value here. This runner pins the verdicts this repository relies
# on, so a hook that stops rejecting is caught here rather than discovered in
# the history.
#
# Each tests/lint/fixtures/commitfixture-*.txt is a commit message:
#
#   commitfixture-accepted.txt     an AI-assisted commit with a fixed role
#   commitfixture-no-trailers.txt  a commit with no trailers at all
#   commitfixture-free-role.txt    an `Assisted-by:` role written as free text
#   commitfixture-ai-coauthor.txt  an AI tool listed as a co-author
#   commitfixture-no-ai.txt        a commit made without AI: `Assisted-by: none`
#   commitfixture-none-used.txt    a near miss of it: `Assisted-by: None used`
#   commitfixture-none-role.txt    `none` with a role: `Assisted-by: none (review)`
#   commitfixture-none-and-tool.txt  `none` beside a line that names a tool
#   commitfixture-role-*.txt       the other five fixed roles, one each
#   commitfixture-outside-block.txt  a trailer above the final paragraph
#   commitfixture-broken-block.txt   a trailer wrapped without indentation
#   commitfixture-unknown-key.txt    a trailer key the hook does not allow
#   commitfixture-miscased-key.txt   an allowed key in the wrong case
#   commitfixture-why-in-block.txt   `Why:` inside the trailer block
#   commitfixture-continuation.txt   a trailer wrapped with indentation
#   commitfixture-merge.txt        a merge message, exempt, with a wrapped trailer
#   commitfixture-revert.txt       a revert message, exempt, with a free-text role
#   commitfixture-scissors.txt     a diff below the scissors line, as from `commit -v`
#
# Each rejected fixture also names part of the message it must be rejected
# with, so a rejection for some other reason fails here.
#
# The hook exits 0 to accept, 1 to reject, and 2 on a usage error such as a
# missing file. Only 0 and 1 are verdicts: a missing fixture or any other exit
# status is a failure here, never a rejection that happens to match.
#
# It needs only sh and awk, so it runs on the TeX-free CI lint runner.
#
# Run from anywhere.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
hook="$root/.githooks/commit-msg"
fixtures="$here/fixtures"
fail=0

echo "== the commit-msg hook's verdicts =="

if [ ! -x "$hook" ]; then
  echo "  FAIL: $hook is missing or not executable"
  echo
  echo "COMMIT-MSG HOOK LINT FAILED"
  exit 1
fi

# expect <fixture> accept
# expect <fixture> reject <part of the message>
expect() {
  local name="$1" want="$2" reason="${3:-}" file="$fixtures/$1" status got output
  if [ "$want" = reject ] && [ -z "$reason" ]; then
    echo "  FAIL: $name: a rejection needs the message it expects"
    fail=1
    return
  fi
  if [ ! -f "$file" ]; then
    echo "  FAIL: fixture $name is missing"
    fail=1
    return
  fi
  output="$("$hook" "$file" 2>&1)"
  status=$?
  case "$status" in
    0) got=accept ;;
    1) got=reject ;;
    *)
      echo "  FAIL: $name: the hook exited $status, which is not a verdict"
      fail=1
      return
      ;;
  esac
  if [ "$got" != "$want" ]; then
    echo "  FAIL: $name was ${got}ed; it should be ${want}ed"
    fail=1
  elif [ "$want" = reject ] && [[ "$output" != *"$reason"* ]]; then
    echo "  FAIL: $name was rejected, but not with \"$reason\":"
    printf '%s\n' "$output" | sed 's/^/    /'
    fail=1
  else
    echo "  $name ${want}ed as intended"
  fi
}

expect commitfixture-accepted.txt accept
expect commitfixture-role-partial.txt accept
expect commitfixture-role-refactor.txt accept
expect commitfixture-role-plan.txt accept
expect commitfixture-role-review.txt accept
expect commitfixture-role-transcription.txt accept
expect commitfixture-no-trailers.txt accept
expect commitfixture-no-ai.txt accept
expect commitfixture-continuation.txt accept
expect commitfixture-merge.txt accept
expect commitfixture-revert.txt accept
expect commitfixture-scissors.txt accept
expect commitfixture-free-role.txt reject \
  'with one role:'
expect commitfixture-none-used.txt reject \
  'with one role:'
expect commitfixture-none-role.txt reject \
  'with one role:'
expect commitfixture-none-and-tool.txt reject \
  'none stands beside another Assisted-by: line'
expect commitfixture-ai-coauthor.txt reject \
  'credits an AI tool as co-author'
expect commitfixture-outside-block.txt reject \
  'sits outside the final paragraph'
expect commitfixture-broken-block.txt reject \
  'breaks the trailer block'
expect commitfixture-unknown-key.txt reject \
  'unknown trailer key Reviewed-by'
expect commitfixture-miscased-key.txt reject \
  'write the trailer key as Assisted-by, not Assisted-By'
expect commitfixture-why-in-block.txt reject \
  'Why: belongs in the body'

echo
if [ "$fail" -eq 0 ]; then
  echo "COMMIT-MSG HOOK LINT PASSED"
else
  echo "COMMIT-MSG HOOK LINT FAILED"
fi
exit "$fail"
