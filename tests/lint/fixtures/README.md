# Lint fixtures

These files pin the verdicts of the lints in `tests/lint/`: each lint runs
itself over its fixtures and fails unless every one gets the verdict in the
tables below.

- They are lint input. They are never compiled, are not part of the Work, and
  are named `<family>fixture-*`, never `careerdossier-*`, so that `build.lua`'s
  source globs cannot pick them up.
- A fixture's header or its row here states the defect and the expected verdict.
  `tests/lint/run-fixture-headers.sh` does not check this directory.
- A defective fixture has one defect, so only its own verdict can fire.
- A fixture resolves against the other fixtures, not against the real tree,
  except where its section says otherwise.

Two lints need whole trees and keep them in subdirectories, each with its own
`README.md`: `version/`, for `tests/lint/run-version-declarations.sh`, and
`modulegraph/`, for `tests/lint/run-module-graph.sh`.

## Option-lint fixtures

`lintfixture-*.sty` pin the verdicts of `tests/lint/run.sh` (issue #233). The
first five hold a complete choice-valued option, or omit or misdirect one half
of the pairing the lint enforces. The next nine are a shared-option generator,
calls to it, and owning packages to compare it with (issue #266). The `help-`
and `summary-` fixtures pin the checks that the copies of an option's help text
agree (issue #780).

| Fixture | Expected verdict |
| --- | --- |
| `lintfixture-complete.sty` | `OK` |
| `lintfixture-no-handler.sty` | `MISSING HANDLER` |
| `lintfixture-no-message.sty` | `MISSING MESSAGE` |
| `lintfixture-wrong-module.sty` | `WRONG MODULE` |
| `lintfixture-wrong-target.sty` | `WRONG TARGET` |
| `lintfixture-generator.sty` | `OK`; the generator the fixtures below call and compare against |
| `lintfixture-template-wrong-module.sty` | `WRONG MODULE` |
| `lintfixture-call-ok.sty` | `OK` |
| `lintfixture-call-wrong-module.sty` | `WRONG MODULE` |
| `lintfixture-call-wrong-path.sty` | `WRONG PATH` |
| `lintfixture-call-unknown.sty` | `UNKNOWN GENERATOR` |
| `lintfixture-call-duplicate.sty` | `DUPLICATE` |
| `lintfixture-parity-ok.sty` | `PARITY OK` |
| `lintfixture-parity-drift.sty` | `VALUE LISTS DIFFER` |
| `lintfixture-help-ok.sty` | `OK` under all three help-text checks |
| `lintfixture-help-drift.sty` | `HELP TEXTS DIFFER` |
| `lintfixture-help-unnamed.sty` | `VALUE NOT NAMED` |
| `lintfixture-summary-ok.sty` | `OK` |
| `lintfixture-summary-drift.sty` | `SUMMARY DIFFERS` |
| `lintfixture-summary-missing.sty` | `NOT LISTED` |
| `lintfixture-summary-unknown.sty` | `UNKNOWN OPTION NAMED` |
| `lintfixture-summary-names.sty` | `NAME LIST DIFFERS` |

Each of the four defective option fixtures keeps a second, complete option
alongside the defective one, so the lint has to single out the right key rather
than condemn the whole file.

## Manual-name fixtures

`manualfixture-*.tex` pin the verdicts of
`tests/lint/run-manual-names.sh` (issues #263, #468). They are checked against
the real Work, except where a list below stands in for it.

| Fixture | Driven check | Expected verdict |
| --- | --- | --- |
| `manualfixture-ok.tex` | all | `OK` |
| `manualfixture-private.tex` | private names | `PRIVATE NAME` |
| `manualfixture-unknown.tex` | public names | `UNKNOWN NAME` |
| `manualfixture-nonames.tex` | public names | `NO NAMES FOUND` |
| `manualfixture-version.tex` | declared release | `VERSION MISMATCH`, with the Work's date |
| `manualfixture-date.tex` | declared release | `DATE MISMATCH`, with the Work's version |
| `manualfixture-alldocumented.tex` | documented names, with `manual-defined-names.txt` | `OK` |
| `manualfixture-documented.tex` | documented names, with `manual-defined-names.txt` | `UNDOCUMENTED NAME` |
| `manualfixture-retired.tex` | public names, with `manual-retired-fixture.txt` | `OK` |
| `manualfixture-retired-outside.tex` | public names, with `manual-retired-fixture.txt` | `RETIRED NAME OUTSIDE THE UPGRADE SECTION` |
| `manualfixture-retired-stale.tex` | public names, with `manual-retired-fixture.txt` | `STALE RETIRED ENTRY` |
| `manualfixture-retired-unknown.tex` | public names, with `manual-retired-fixture.txt` | `UNKNOWN NAME` |
| `manualfixture-retired-defined.tex` | public names, with `manual-retired-defined.txt` | `RETIRED NAME DEFINED IN THE WORK` |
| `manualfixture-retired.tex` | public names, with `manual-retired-malformed.txt` | `MALFORMED RETIRED ENTRY` |
| `manualfixture-ok.tex` | public names, with a list that does not exist | `NO RETIRED LIST` |

The public-names check reads a list of retired names, each allowed only in the
manual's section "Upgrading from an earlier release". A fixture reads a fixture
list, never `tests/lint/manual-retired-names.txt`: `manual-retired-none.txt`,
which declares none, unless the table names another. `manual-retired-fixture.txt`
declares one name that exists in no file of the Work, and
`manual-retired-defined.txt` declares `\CDossierSetup`, which the Work defines.

`manualfixture-ok.tex` declares no release of its own. Its version and date are
the placeholders `@WORK-VERSION@` and `@WORK-DATE@`, which the self-check
replaces with the Work's declaration before the release check reads it, so a
release bump needs no edit here. `manualfixture-version.tex` and
`manualfixture-date.tex` each fix the one value that must disagree with the
Work.

`manual-defined-names.txt` lists three names that stand in for the ones the Work
defines, so that a fixture manual need not document them all.
`manualfixture-alldocumented.tex` documents all three, and
`manualfixture-documented.tex` two of them.

`manualfixture-documented.tex` deliberately does not name the undocumented
command even in a TeX comment: the lint reads the manual's comments too, so the
name would count as documented.

## Token-value fixtures

`tokenfixture-*` pin the verdicts of `tests/lint/run-token-values.sh` (issue
#487), which compares the calibrated numbers the manual states against the
ones `careerdossier-tokens.sty` declares, and the
token table in `tests/README.md` against the spacing tokens it allocates (issue
#590).

That lint's fixtures come in two halves, because it compares two files rather
than reading one. The source half is held fixed and the document half varies:

| Fixture | Role |
| --- | --- |
| `tokenfixture-source.sty` | the source side for every case below — one token of each declared shape |
| `tokenfixture-nosource.sty` | a source that declares nothing the lint parses → `NO SOURCE VALUES` |
| `tokenfixture-noskip.sty` | a source that sets ratios but allocates no token with `\skip_new:N` → `NO SPACING TOKENS` |

| Fixture | Driven check | Expected verdict |
| --- | --- | --- |
| `tokenfixture-tables-ok.tex` | all three calibrated-value tables, one row wrapped over two lines | `OK` |
| `tokenfixture-tables-ratio.tex` | vertical rhythm | `RATIO MISMATCH` |
| `tokenfixture-tables-value.tex` | vertical rhythm | `VALUE MISMATCH` |
| `tokenfixture-tables-dropped.tex` | vertical rhythm | `MISSING ROW` |
| `tokenfixture-tables-extra.tex` | vertical rhythm | `UNKNOWN TOKEN` |
| `tokenfixture-tables-scale.tex` | type scale | `SCALE MISMATCH` |
| `tokenfixture-tables-derived.tex` | derived metrics | `FACTOR MISMATCH` |
| `tokenfixture-tables-derived-value.tex` | derived metrics | `VALUE MISMATCH` |
| `tokenfixture-tables-notable.tex` | all three calibrated-value tables | `NO TABLE FOUND` |
| `tokenfixture-manual-ok.tex` | the manual's `fontsize` table | `OK` |
| `tokenfixture-manual-value.tex` | the manual's `fontsize` table | `MANUAL VALUE MISMATCH` |
| `tokenfixture-manual-unknown.tex` | the manual's `fontsize` table | `UNKNOWN ROLE` |
| `tokenfixture-manual-notable.tex` | the manual's `fontsize` table | `NO TABLE FOUND` |
| `tokenfixture-testing-ok.md` | the `tests/README.md` token table | `OK` |
| `tokenfixture-testing-dropped.md` | the `tests/README.md` token table | `MISSING ROW` |
| `tokenfixture-testing-extra.md` | the `tests/README.md` token table | `UNKNOWN TOKEN` |
| `tokenfixture-testing-notable.md` | the `tests/README.md` token table | `NO TABLE FOUND` |

`tokenfixture-source.sty` declares its two spacing tokens under names the real
`careerdossier-tokens.sty` does not use, so a check that had quietly fallen
back to reading the real source would report `UNKNOWN TOKEN` on the `OK`
fixture rather than pass it. Two of the `-notable` fixtures carry near-miss
headings, as a heading renamed in an edit would be; `-manual-notable` keeps its
heading and has no table under it.

## Prose section pointer fixtures

`pointerfixture-*.md` pin the verdicts of
`tests/lint/run-prose-pointers.sh` (issue #559). They resolve against each
other, never against the real tree, and `pointerfixture-target.md` is the only
one any of them cites.

| Fixture | Expected verdict |
| --- | --- |
| `pointerfixture-resolvable.md` | `OK` |
| `pointerfixture-bad-file.md` | `no such file` |
| `pointerfixture-bad-heading.md` | `no heading of that name` |
| `pointerfixture-wrapped.md` | `OK` |
| `pointerfixture-sibling.md` | `OK` |
| `pointerfixture-fenced.md` | `OK` |
| `pointerfixture-fenced-heading.md` | `no heading of that name` |
| `pointerfixture-second-name.md` | `no heading of that name` |
| `pointerfixture-in-form.md` | `OK` |
| `pointerfixture-in-bad-heading.md` | `no heading of that name` |
| `pointerfixture-old-parenthetical.md` | `write this parenthetical citation as` |
| `pointerfixture-old-section.md` | `write this section citation as` |
| `pointerfixture-old-bare-quoted.md` | `write this bare-quoted citation as` |

The first seven are written in the template form. `-in-form` pins the
templates' other form, a name before `in` and a path, and a bare path without
backticks; `-in-bad-heading` pins a missing heading in that form. The three
`-old-` fixtures each resolve, and pin the rejection of a form the convention
retired.

`-wrapped` carries a pointer split across a newline and a section name split
across one. `-sibling` and `-resolvable` both cite a file that exists only beside
them and not at the repository root, so a lint that resolved only root-relative
paths would fail them. `-fenced` puts an unresolvable pointer inside a fence,
where it is illustration.

`-fenced-heading` cites a `#` comment inside its own fence, so a lint that read
every `#` line of a target as a heading would pass it.

`-second-name` carries one citation with two names, the first valid and the
second not, so a lint that read only the first name of a citation would pass it.

## Anchor-link fixtures

`anchorfixture-*.md` pin the verdicts of `tests/lint/run-markdown-anchors.sh`
(issue #407). They link into `anchorfixture-target.md` or into themselves. Each
`OK` also states how many links must have been checked, so that a scan that
stopped early cannot pass.

| Fixture | Expected verdict |
| --- | --- |
| `anchorfixture-resolvable.md` | `OK`, 4 links; an external link and a non-Markdown target are not counted |
| `anchorfixture-same-file.md` | `OK`, 1 link |
| `anchorfixture-collapse.md` | `OK`, 2 links: each space beside removed punctuation is one hyphen |
| `anchorfixture-fenced.md` | `OK`, 1 link: a link or a heading inside a fence is an example |
| `anchorfixture-inline-code.md` | `OK`, 1 link: a link inside a code span is an example |
| `anchorfixture-bad-anchor.md` | `no heading in` |
| `anchorfixture-bad-file.md` | `no such file` |

## Layout fixtures

`layoutfixture-*.txt` pin the verdicts of `tests/lint/run-agents-layout.sh`
(issue #584). Each one is a "Layout" section compared against the same
`layoutfixture-manifest.txt`, whose second group opens with a prose paragraph
and whose "Not distributed" group holds a line shaped like an entry: neither
may be read as one. The files are `.txt`, not `.md`, so the Markdown lints do
not read them as documents.

| Fixture | Expected verdict |
| --- | --- |
| `layoutfixture-ok.txt` | `OK` |
| `layoutfixture-missing.txt` | `missing from "Layout": LICENSE` |
| `layoutfixture-extra.txt` | `not in manifest.txt: CLAUDE.md` |
| `layoutfixture-wrong-group.txt` | `missing from "Layout": README.md, under "Distributed with the Work"` |
| `layoutfixture-order.txt` | `same entries in another order` |
| `layoutfixture-empty.txt` | `no entries parsed` |

## Commit-message hook fixtures

`commitfixture-*.txt` pin the verdicts of `tests/lint/run-commit-msg-hook.sh`
(issue #573). Each is a whole commit message, given to `.githooks/commit-msg`
as git would give it.

| Fixture | Expected verdict |
| --- | --- |
| `commitfixture-accepted.txt` | accepted: the `full implementation` role |
| `commitfixture-role-partial.txt` | accepted: the `partial implementation` role |
| `commitfixture-role-refactor.txt` | accepted: the `refactor` role |
| `commitfixture-role-plan.txt` | accepted: the `plan` role |
| `commitfixture-role-review.txt` | accepted: the `review` role |
| `commitfixture-role-transcription.txt` | accepted: the `transcription` role |
| `commitfixture-no-trailers.txt` | accepted: no trailers at all |
| `commitfixture-no-ai.txt` | accepted: `Assisted-by: none` |
| `commitfixture-continuation.txt` | accepted: a trailer wrapped with indentation |
| `commitfixture-merge.txt` | accepted: a merge message, which is exempt, with a wrapped trailer |
| `commitfixture-revert.txt` | accepted: a revert message, which is exempt, with a free-text role |
| `commitfixture-scissors.txt` | accepted: a diff below the scissors line, as `git commit -v` adds |
| `commitfixture-free-role.txt` | rejected: a role written as free text |
| `commitfixture-none-used.txt` | rejected: `None used` in place of `none` |
| `commitfixture-none-role.txt` | rejected: `none` with a role |
| `commitfixture-none-and-tool.txt` | rejected: `none` beside a line that names a tool |
| `commitfixture-ai-coauthor.txt` | rejected: an AI tool as co-author |
| `commitfixture-outside-block.txt` | rejected: a trailer above the final paragraph |
| `commitfixture-broken-block.txt` | rejected: a trailer wrapped without indentation |
| `commitfixture-unknown-key.txt` | rejected: a trailer key the hook does not allow |
| `commitfixture-miscased-key.txt` | rejected: an allowed key in the wrong case |
| `commitfixture-why-in-block.txt` | rejected: `Why:` inside the trailer block |

The runner also checks part of the message each rejected fixture must be
rejected with, so a rejection for another reason fails the lint.

`-free-role.txt` is the case that made the hook necessary: both AI-assisted
commits on `main` before #573 gave a sentence as the `Assisted-by:` role.
`-no-ai.txt` is a commit made without any AI tool, whose whole value is `none`
(#855); `-none-used.txt` and `-none-role.txt` are near misses of it, which only
the exact value `none` keeps out.

## Docs-only classifier fixtures

`docsonlyfixture-*.txt` pin the `--paths` verdicts of `tests/lib/docs-only.sh`,
driven by `tests/lint/run-docs-only.sh` (issue #603). Each is a path list, one
path per line, as `git diff --no-renames --name-only` prints it. The expected
verdicts follow the path list `CONTRIBUTING.md`, "CI expectations", documents.

| Fixture | Expected verdict |
| --- | --- |
| `docsonlyfixture-docs.txt` | docs-only: one path under each entry of the list, and `README.md`, which does not ship |
| `docsonlyfixture-sty.txt` | full: a docs edit and a `.sty` |
| `docsonlyfixture-manual.txt` | full: `doc/careerdossier.tex`, which the `manual` job builds |
| `docsonlyfixture-makefile.txt` | full: `Makefile` |
| `docsonlyfixture-workflow.txt` | full: `.github/workflows/build.yml`, beside `.github/ISSUE_TEMPLATE/` |
| `docsonlyfixture-rename.txt` | full: a `.sty` renamed into `.agents/`, listed as both sides |
| `docsonlyfixture-classifier.txt` | full: `tests/lib/docs-only.sh` itself |
| `docsonlyfixture-readme.txt` | full: `README-CTAN.md`, which `build.lua` ships (#691) |
| `docsonlyfixture-changelog.txt` | full: `CHANGELOG.md`, which `build.lua` ships (#691) |
| `docsonlyfixture-empty.txt` | full: an empty change |

Each "full" list but the last keeps a docs path beside the one that disqualifies
it, so the classifier has to single out that path rather than reject the list
whole. The working-tree cases build their repository at run time and have no
fixture file.

## Testphase-key fixtures

These pin the verdicts of `tests/lint/run-testphase-keys.sh` (issue #478), which
reports a LaTeX Lab testphase key named outside `careerdossier-components.sty`.

| Fixture | Verdict |
| --- | --- |
| `testphasefixture-code.cls` | a key set in code → reported |
| `testphasefixture-comment.cls` | a key named only in a comment → reported, because comments count |
| `testphasefixture-clean.cls` | only the stable tagpdf API → not reported |

## Fixture-header fixtures

These pin the verdicts of `tests/lint/run-fixture-headers.sh` (issue #534).

| Fixture | Backlog | Verdict |
| --- | --- | --- |
| `headerfixture-named.tex` | `headerbacklog-empty.txt` | `OK` |
| `headerfixture-unnamed.tex` | `headerbacklog-empty.txt` | `UNNAMED FIXTURE` |
| `headerfixture-unnamed.tex` | `headerbacklog-ok.txt` | `OK`: declared, with a reason |
| `headerfixture-unnamed.tex` | `headerbacklog-noreason.txt` | `NO REASON` |
| `headerfixture-unnamed.tex` | `headerbacklog-stale.txt` | `STALE ENTRY`: it also lists a file that does not exist |
| `headerfixture-named.tex` | `headerbacklog-fixed.txt` | `FIXED, DROP THE ENTRY` |
| `headerfixture-unnamed.tex`, `headerfixture-unnamed-2.tex` | `headerbacklog-over.txt` | `OVER THE FROZEN SIZE`: two entries, frozen at one |

## Name-coverage fixtures

These pin the verdicts of `tests/lint/run-name-coverage.sh` (issue #694).
`namefixture-work.sty` stands in for the Work: it defines two public names,
`\CDossierFixtureTested` and `\CDossierFixtureUntested`, and mentions a third
only in a comment. `namefixture-partial.lvt` names the first and discusses the
second only in a comment; `namefixture-full.lvt` names the second. Like the
files above they are lint input and are never compiled.

| Tests | Verdict |
| --- | --- |
| `namefixture-partial.lvt`, `namefixture-full.lvt` | `OK` |
| `namefixture-partial.lvt` | `UNTESTED NAME`: a comment covers nothing |

## TeX Live digest fixtures

`digestfixture-*.yml` pin the verdicts of `tests/lint/run-texlive-digest.sh`
(issue #736). They are lint input, written in the shape of a workflow's
`container:` lines, and never run as workflows: GitHub reads only
`.github/workflows/`. Their digests are placeholders, not real images.

| Fixtures | Expected verdict |
| --- | --- |
| `digestfixture-agree.yml`, `digestfixture-agree-2.yml` | `OK` |
| `digestfixture-differ.yml` | `DIGESTS DIFFER`: two jobs in one file |
| `digestfixture-agree.yml`, `digestfixture-other.yml` | `DIGESTS DIFFER`: one digest per file, not the same one |
| `digestfixture-none.yml` | `NO DIGEST`: a tag, no digest |
