#!/usr/bin/env bash
# run-texlive-digest.sh — every workflow pins one TeX Live digest (#736)
#
# CI runs each TeX job in the `texlive/texlive` container, pinned by image
# digest (`CONTRIBUTING.md`, "Pinned dependencies"), and writes the digest out
# once per job. A bump that misses one copy would leave two TeX Live releases
# testing one commit.
#
# Across the workflow files under .github/workflows, this asserts that every
# `texlive/texlive@sha256:<hex>` reference names the same digest, and that there
# is at least one. It does not assert that the digest is current, or that every
# TeX job uses the container.
#
# The fixtures under tests/lint/fixtures/digestfixture-* run through the same
# function: two files that agree must pass; a file with two digests, two files
# that each hold a different one, and a file with none must fail.
#
# Requirements: bash, awk, and git. Run from anywhere. No TeX.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
fixtures="$here/fixtures"
fail=0

# A pinned reference to the image.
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
      # One block per digest: each file that names it, how often, and its first
      # line there, so that the odd one out is a short block. Fields: file, line,
      # `texlive/texlive@sha256`, hex.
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
