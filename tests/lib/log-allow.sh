#!/usr/bin/env bash
# log-allow.sh — the log warnings a clean build may carry.
#
# A library, sourced rather than executed: tests/smoke/run.sh,
# tests/extraction/run.sh, tests/examples/run.sh, and tests/examples/blocks.sh
# pass LOG_ALLOW to runner_log_scan, which matches it without regard to case.
#
# Each entry is anchored to the start of the one line it allows and names the
# warning, never only the package: a bare package name would allow every
# warning that package raises.
#
#   rerunfilecheck  hyperref's .out file did not exist before the first pass,
#                   and a suite that asserts no page number runs only one.
#   Label(s)        the same, for the .aux file's labels.
#   tagpdf          a tagged fixture has no mathematics, so it loads neither
#                   math package tagpdf asks for.
# shellcheck disable=SC2034  # read by the runners that source this file
LOG_ALLOW='^Package rerunfilecheck Warning: File |^LaTeX Warning: Label\(s\) may have changed|^Package tagpdf Warning: Neither unicode-math nor lua-unicode-math has been'
