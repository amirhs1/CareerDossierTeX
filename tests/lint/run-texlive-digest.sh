#!/usr/bin/env bash
# run-texlive-digest.sh — every workflow pins one TeX Live digest (#736)
#
# CI runs each TeX job in the `texlive/texlive' container, pinned by image
# digest rather than by tag (CONTRIBUTING.md, "Pinned dependencies"). The
# digest is written out once per job: 16 times in build.yml and once in
# verapdf-scheduled.yml when this lint landed. A bump that misses one copy
# leaves two TeX Live releases testing the same commit, and nothing failed to
# say so: the bump procedure named only build.yml.
#
# WHAT IT ASSERTS
#
# Across the workflow files under .github/workflows, every
# `texlive/texlive@sha256:<hex>' reference names the same digest, and there is
# at least one. A tree with none fails too: a search that has stopped matching
# reports no difference, and would pass whatever the workflows say.
#
# WHAT IT DOES NOT ASSERT
#
# That the digest is current, or that every TeX job uses the container: a bump
# is a decision (CONTRIBUTING.md, "Bumping the pinned TeX Live image"), and
# which job needs TeX is the workflow's business. It reads text and runs no
# TeX, Docker, or network call.
#
# WHICH FILES
#
# `git ls-files --cached --others --exclude-standard', so a new workflow is
# checked before it is staged (#745); the same pattern serves the assertion and
# the controls, which name their fixtures explicitly.
#
# THE CONTROLS
#
# Four fixtures under tests/lint/fixtures/ run through the same function as
# the assertion: two files that agree must pass; a file with two digests, and
# two files that each hold a different one, must fail; a file with none must
# fail. The cross-file control is the case the lint exists for: build.yml and
# verapdf-scheduled.yml are two files.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fixtures="$here/fixtures"
fail=0

# The reference as #736's acceptance command spells it.
pattern='texlive/texlive@sha256:[0-9a-f]+'

# verdict <file>... -- prints OK, NO DIGEST, or DIGESTS DIFFER, then, for a
# difference, each reference with its file and line. Returns 0 only for OK.
verdict() {
  local refs distinct count
  refs="$(grep -noE "$pattern" "$@" /dev/null || true)"
  distinct="$(printf '%s\n' "$refs" | sed -n 's/^[^:]*:[0-9]*://p' | sort -u)"
  count="$(printf '%s\n' "$distinct" | sed '/^$/d' | wc -l | tr -d ' ')"
  case "$count" in
    0)
      echo "NO DIGEST"
      return 1
      ;;
    1)
      echo "OK"
      return 0
      ;;
    *)
      # One block per digest: each file that names it, how often, and its
      # first line there. The odd one out is then a short block, not one row
      # among seventeen. Fields: file, line, `texlive/texlive@sha256', hex.
      echo "DIGESTS DIFFER"
      printf '%s\n' "$refs" | sed "s|^$root/||" | awk -F: '
        !(($4, $1) in c) { first[$4, $1] = $2; files[$4] = files[$4] " " $1 }
        { c[$4, $1]++ }
        END {
          for (d in files) {
            printf "    sha256:%s\n", d
            k = split(substr(files[d], 2), f, " ")
            for (i = 1; i <= k; i++)
              printf "      %s: %d, from line %s\n", f[i], c[d, f[i]], first[d, f[i]]
          }
        }'
      return 1
      ;;
  esac
}

echo "== ASSERTION: the workflows pin one TeX Live digest =="
workflows=()
while IFS= read -r f; do
  [ -n "$f" ] && workflows+=("$root/$f")
done <<EOF
$(git -C "$root" ls-files --cached --others --exclude-standard \
    -- '.github/workflows/*.yml' '.github/workflows/*.yaml')
EOF
if [ "${#workflows[@]}" -eq 0 ]; then
  echo "  FAIL: no workflow file found under .github/workflows."
  fail=1
elif out="$(verdict "${workflows[@]}")"; then
  echo "  $out: ${#workflows[@]} workflow files, one digest."
else
  printf '  FAIL: %s\n' "$out"
  echo
  echo "  Replace the digest in every workflow at once; see CONTRIBUTING.md,"
  echo "  \"Bumping the pinned TeX Live image\"."
  fail=1
fi

# control <name> <expected verdict> <fixture>... -- runs verdict over the
# fixtures and compares its first line with the expected one.
control() {
  local name="$1" want="$2" got
  shift 2
  got="$(verdict "$@" | sed -n '1p')"
  if [ "$got" = "$want" ]; then
    echo "  OK: $name -> $got"
  else
    echo "  FAIL: $name -> $got, expected $want"
    fail=1
  fi
}

echo
echo "== CONTROLS: the same function over tests/lint/fixtures/ =="
control "two files that agree" "OK" \
  "$fixtures/digestfixture-agree.yml" "$fixtures/digestfixture-agree-2.yml"
control "two digests in one file" "DIGESTS DIFFER" \
  "$fixtures/digestfixture-differ.yml"
control "a different digest in a second file" "DIGESTS DIFFER" \
  "$fixtures/digestfixture-agree.yml" "$fixtures/digestfixture-other.yml"
control "no digest" "NO DIGEST" \
  "$fixtures/digestfixture-none.yml"

echo
if [ "$fail" -eq 0 ]; then
  echo "TEX LIVE DIGEST LINT PASSED"
else
  echo "TEX LIVE DIGEST LINT FAILED"
fi
exit "$fail"
