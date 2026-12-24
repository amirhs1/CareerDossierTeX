#!/usr/bin/env bash
# run-ctan-config.sh — the CTAN packaging configuration in build.lua (#264)
#
# A driver: the assertions live in tests/lint/ctan-config.lua, because the
# version `l3build ctan` would publish exists only once build.lua is loaded.
# This finds `texlua`, which ships with the TeX Live that `l3build` needs, and
# runs the checker from the repository root. A missing `texlua` fails: a check
# that could not be performed is not a check that passed.
#
# Requirements: bash and texlua. Run from anywhere.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"

if ! command -v texlua >/dev/null 2>&1; then
  echo "== CTAN packaging configuration (build.lua) =="
  echo "  texlua NOT FOUND"
  echo "    -> this lint loads build.lua to read the version l3build would"
  echo "       publish, which no grep can see; install TeX Live (the same one"
  echo "       l3build needs) or run this on a machine that has it."
  echo
  echo "CTAN CONFIGURATION LINT FAILED"
  exit 1
fi

# ctan-config.lua resolves build.lua's relative paths against the directory it
# is given, and build.lua reads careerdossier-base.sty relative to the working
# directory, so both have to be the repository root.
cd "$root" || exit 1
texlua tests/lint/ctan-config.lua "$root"
