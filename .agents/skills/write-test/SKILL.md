---
name: write-test
description: Write or change a test under tests/: an l3build regression test, a smoke, layout, extraction, bibliography, links, metadata, annotations, or tagging fixture, an example property test, or a lint. Use when a change needs its test, or when adding or changing a baseline; not for probes that are never committed.
---

# Write a test

## Before you write

1. Pick the suite from what the module owns: `tests/README.md`, "Match the
   test to the module". Extend the module's existing `.lvt` before adding
   one, and cover what `tests/README.md`, "Coverage expectations", asks of
   the change.
2. Start from the test-case list in the approved acceptance criteria: for
   each case, the behavior, the input, and the source of the expected value.
   Do not add cases the list lacks without saying so.
3. Leave other files' tests as they are; when rewriting a file, carry forward
   every test that still states a valid contract.
4. Show the red run before the fix, even for a defect that does not crash:
   `tests/README.md`, "Test-driven where practical; test-as-you-go always".
   Run the `Makefile` target: `make regression TEST=<name>`, or
   `make smoke FIXTURE=<pattern>` and the same for `layout`, `extract-test`,
   and `tagging`. Once the fix is in your tree, run the new test against
   `origin/main` in a detached worktree instead, with the sandbox off for the
   two `git worktree` commands. Run the block in one shell, since `SCRATCH`
   does not outlive it:

   ```bash
   SCRATCH=$(mktemp -d)   # a new folder outside the repository
   git fetch origin main
   git worktree add --detach "$SCRATCH/prefix" origin/main
   cp tests/regression/<name>.lvt tests/regression/<name>.tlg \
     "$SCRATCH/prefix/tests/regression/"
   make -C "$SCRATCH/prefix" regression TEST=<name>   # expect a non-zero exit
   git worktree remove --force "$SCRATCH/prefix"
   ```

   For another suite, copy the fixture and its baselines. In the pull
   request, give how many cases failed, their names, and one failing value
   pair, expected against got, or why the failure could not be shown
   (`.github/pull_request_template.md`, "Checks run").

## Each test

5. Open the file with a comment naming the issue and the claim that is false
   if the test fails, as `tests/regression/resume-entry-edges.lvt` does.
6. In an `.lvt`: `\input{regression-test}`, `\START`, one `\TEST` per claim,
   and `\OMIT`…`\TIMO` around log output the test does not assert, such as
   allocation numbers. Sources: the `l3build` manual (CTAN,
   `macros/latex/contrib/l3build/l3build.pdf`), "2 Writing test files" and
   "1.12 Output normalization"; Mittelbach, Robertson, and the LaTeX3 team,
   "l3build: A modern Lua test suite for TeX programming", TUGboat 35:3
   (2014), "3.1 Modes of testing" and "4.3 The structure of test files"; and
   `latex3/latex2e` `base/testfiles/` as a worked corpus.
7. `\TYPE` the measured value, not the token's definition: `tests/README.md`,
   "Spacing tokens: reporting a value is not rendering a gap".
8. Give a fixture the assertions it should get. In the layout, tagging,
   extraction, and links suites, add its entries to the suite's
   `assertions.txt`; in the smoke suite, add its line to the `cases` list in
   `tests/smoke/run.sh`; a tagging fixture's `-ua2` name marks the UA-2
   variant (`tests/README.md`, "The suites"). A fixture left out of its table
   or list, or a misnamed `-ua2`, asserts less than it appears to.
9. Take each expected value from documented behavior, a page a person
   inspected, an independent implementation, or a reproducible computation,
   and name it in the commit's `Ground-truth-source:` trailer (`AGENTS.md`,
   "Provenance"). Output that `l3build save` wrote is not a source. With none
   of the four, test a property, such as the same input giving the same
   output or a missing field leaving no stray separator; say so in the header
   comment, and omit the trailer.
10. A new lint carries a fixture with a planted violation it must reject:
    `tests/README.md`, "Section-sign lint".

## After you write

11. Read the whole new baseline or its diff before committing it, and
    regenerate every line that echoes a changed value: `tests/README.md`,
    "Baselines are load-bearing". Never regenerate a baseline or weaken a
    test to turn a suite green (`AGENTS.md`, "Do not").
12. Regenerate baselines only with `make update-baselines FIXTURE=<pattern>`,
    and report each one it names as left as committed: `tests/README.md`,
    "Regenerating baselines". Report every gate the runner's summary says it
    skipped, such as veraPDF for `-ua2`: `tests/README.md`, "Tagged-PDF suite".
13. Run the focused target, then the affected suites, then the rest of the
    pull request gate in `AGENTS.md`, "Commands". Report what each printed under
    `.github/pull_request_template.md`, "Checks run".

## Example

```tex
% contact-separators.lvt — issue #<n>: a missing phone or website leaves
% no stray separator in the contact line. Property test: no reference
% rendering exists.
```

Not: `% Test the contact line.` (it states no claim).
