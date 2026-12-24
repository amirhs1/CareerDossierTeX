# Testing CareerDossierTeX

This file is for whoever writes, changes, or runs a test under `tests/`. Three
things live here: the rules a change has to meet before its tests count as
done, how to run the suites locally, and a map of the harness that runs them.

The mechanism of a suite is not one of them, nor is the full list of targets,
though "Visual review targets" tabulates its own group. `make help` lists every
target with a one-line description. Each runner under
`tests/` opens with a header comment stating what it asserts and why, at the
code that does it. This file points at both rather than repeating either, so
that a suite and its description cannot drift apart.

[`../CONTRIBUTING.md`](../CONTRIBUTING.md) owns the surrounding workflow — how
to propose, build, commit, and submit a change — and its "Testing" section
states the one-sentence obligation this file details.

Read the section that covers the concern you are changing; there is no
expectation that anyone reads it end to end.

## Test-driven where practical; test-as-you-go always

Do not schedule known feature tests for the end of a milestone. A feature, fix,
or behavior-changing refactor is incomplete until the smallest relevant test is
committed with it. When practical:

1. add a test that demonstrates the missing or incorrect behavior;
2. run it and confirm it fails for the expected reason;
3. implement the behavior;
4. run the focused test and the affected broader suites;
5. commit the test and implementation in the same pull request.

If a pre-implementation failure cannot be demonstrated safely—for example, a
new class does not exist yet—add the fixture alongside the first implementation
commit and explain the limitation in the pull request.

Dedicated test issues are reserved for shared harness work, cross-cutting
quality improvements, or explicit legacy test debt. They are not a substitute
for the tests a feature's own acceptance criteria require, and never a way to
postpone them.

### What lives in `tests/`

All automated test sources, expected outputs, fixtures, and runners belong
under `tests/`:

| Path | Holds |
| --- | --- |
| `tests/lint/` | source-level invariants no compiled fixture can assert; one script per lint and their self-test `fixtures/` |
| `tests/regression/` | `l3build` `.lvt` sources and `.tlg` baselines, one pair per module concern; `support/` holds shared bodies, which `l3build` copies into the test directory before each run |
| `tests/smoke/` | supported builds (`*-valid`), required failures (`*-bad-*`, `*-missing-*`), and the manual's templates |
| `tests/extraction/` | text-layer round trips: fixtures plus `*.expected.txt` (Poppler) and `*.pdfkit.txt` (PDFKit) baselines |
| `tests/layout/` | multi-page and long-value stress sources, the `.awk` scripts that read a build's log or extracted text, and every visual-review renderer |
| `tests/links/` | copy-paste integrity fixtures, `links.bib`, and `link-token-check.awk` |
| `tests/metadata/` | default- and tagged-path PDF catalog metadata fixtures |
| `tests/annotations/` | link-annotation action-type fixtures |
| `tests/bibliography/` | Biber sorting and identifier-precedence fixtures over `publications.bib` |
| `tests/examples/` | the property runner over the shipped examples; no fixtures and no baselines |
| `tests/tagging/` | tagged, untagged, and `-ua2` fixtures with `*.structure.txt` and `*.mupdf.txt` baselines; `reports/` is generated |
| `tests/spacing/` | the node-level spacing probe (`probe.lua`) and its report drivers |
| `tests/lib/` | shared helpers: `fanout.sh` (per-fixture concurrency), `text.sh` (three-state extracted-text guards), `runner.sh` (the runners' compile, log scan, normalization, and baseline comparison), `assertions.sh` (which fixture gets which assertion, from a suite's `assertions.txt`) |
| `tests/lib/control.sh` | runs one check over an input made to break its property, and fails the suite when the check stays silent |
| `tests/lib/work.sh` | what the lints read of the Work: its file list from `manifest.txt`, and TeX code without its comments |
| `tests/check-parallel.sh` | the `make check` driver |

One part of a fixture's name is load-bearing: `-ua2` marks the UA-2 variant. A
smoke fixture's verdict is not in its name, although `*-valid` and `*-bad-*`
are the usual spellings: the `cases` list in `tests/smoke/run.sh` sets it, so
`resume-unknown-option` must fail. Which assertions a layout,
tagging, extraction, or links fixture gets is not in its name: each of those
suites keeps an `assertions.txt`, one `<fixture> <key> [<value>]` entry per
line, read through `tests/lib/assertions.sh` (#781). A runner refuses a table
that names a fixture no longer on disk, so a renamed fixture fails the run
until its entries follow it, and then keeps every assertion it had. The
assertion-table lint checks the same before any suite builds.
`.inc`/`.inc.tex` files are shared bodies included by several fixtures, so one
edit moves every fixture that includes it.

Create subdirectories only when the first real test needs them. Keep
user-facing demonstrations under `examples/`; tests may compile those examples,
but must not hide focused fixtures among them.

### Match the test to the module

Test-as-you-go is not one uniform activity. What "the smallest relevant test"
means depends on what the module owns, so match the test type to the concern:

- **Observable logic** — values, options, errors, or emitted structure — can be
  asserted directly by a log diff. Write a focused `l3build` regression test
  (`.lvt` source with a saved `.tlg` baseline) under `tests/regression/` as the
  behavior is added, in the same rhythm as writing a `test_*.py` beside each
  Python module. This is where a pre-implementation failing test is usually
  practical and most valuable. **No module is exempt.** Every shared package
  and every class already has such coverage so extend the existing file for
  that module rather than assuming a class does not need one.
- **Layout behavior** — the visual result the classes own — is what no log diff
  fully captures, and it takes coverage _in addition to_ the regression test:
  smoke tests (compiles clean, expected diagnostics), extraction tests (text
  present and in logical order), tagging fixtures, and a small set of reviewed
  reference PDFs. Final layout correctness stays a human visual check. Do not
  force brittle per-line-break or per-metric assertions onto a class before its
  design has settled.

When a change spans both — a shared package edit that both classes render — add
or update the unit-level regression for the shared logic _and_ re-run the
smoke, extraction, and layout coverage for both classes.

### Reproduce a mechanism below the level of a suite

The tests above are what a change must _ship_. They are usually the wrong
instrument for finding out how something behaves in the first place, and
reaching for a suite to answer that question is the most expensive habit
available here.

Reproduce a mechanism at the smallest scale that exhibits it, and use a suite
only to confirm. Three practical consequences:

- **A probe is not a test and is not committed.** It answers a question, gets
  quoted in the issue or PR where the number matters, and is thrown away. What
  ships is the committed test that would fail without the change.
- **Sequence the expensive runs last.** Finish the design, then run the full
  campaign. Re-running a suite because the script changed underneath it is the
  common way a day disappears.
- **Prefer the scoping the runners already give you** — `FIXTURE=` and `TEST=`,
  see "Scoping a suite while you iterate" below — over a full run,
  right up until the run that has to be full.

`CONTRIBUTING.md`, "Issue workflow", carries the matching obligation on the
other side: an issue that prescribes a mechanism records what would refute it.

## Baselines and layers

### Baselines are load-bearing

A saved baseline (an `l3build` `.tlg`, or the committed extraction reference)
is the assertion. Capturing it is not a formality: an incorrect baseline
silently records a bug as the expected result. Whenever you save or regenerate
a baseline:

1. do it only for an output change that is intended and understood;
2. read the new baseline, or its diff against the previous one, and confirm
   every change is one you meant to make;
3. commit the baseline in the same change as the behavior it describes.

Never regenerate a baseline merely to make a red suite green. A `.tlg` may echo
the same value several times; regenerate every affected line, not the first
one.

### Regenerating baselines

`make update-baselines FIXTURE=<pattern>` regenerates every committed baseline
the pattern selects, in every suite that keeps one: the `.tlg` files through
`l3build save`, and the extraction, tagging, and bibliography text through each
runner's own `--update`. The pattern matches as it does in every runner, a glob
anywhere in a fixture's name; it is required, and `FIXTURE='*'` selects
everything. The target is never part of `check`.

Three kinds of baseline need a tool some platforms lack: `*.pdfkit.txt` needs
macOS with `osascript`, `*.mupdf.txt` needs `mutool`, and `*.tlg` needs
`l3build`. The run ends by naming each selected baseline it left as committed,
and why, then lists the changed files under `tests/` for review. A baseline
left behind still describes the old output, so regenerate it where the tool
exists before the change merges (#781).

### The five test layers

Every automated check here belongs to one of five layers, and the layer decides
what a failure means:

1. **Class/package regression tests** — API behavior, options, errors,
   grouping, and load order, through `l3build`.
2. **PDF extraction tests** — characters, spaces, reading order, and semantic
   adjacency.
3. **PDF structural tests** — syntax, embedded fonts, metadata, tags, and
   accessibility claims.
4. **Rendered-page tests** — overlap, clipping, density, page breaks, contrast.
5. **Real-portal tests** — parsed preview or autofill where possible.

Add each layer's focused fixture with the implementation it validates, in the
order "Test-driven where practical; test-as-you-go always" sets above.

### Coverage expectations

Changes affecting a shared package should test every affected class. There are
four: resume, cover letter (industry and academic families), academic CV, and
statement.

This is the one statement of the coverage matrix — which document families,
required and optional fields, engine and option errors, extraction, tagging,
links, and bibliography cases a change has to cover. Nothing summarizes it
elsewhere, because a summary is what drifts. Cover the relevant parts:

- each affected document family: resume, industry letter, academic letter,
  academic CV, and each affected statement `type`;
- missing required `name` with a clear error, per affected class;
- missing optional `phone` and `website` without stray separators;
- long URL or contact field, and contact-line wrapping;
- two-page output, page furniture, and single-page suppression;
- text extraction and logical reading order, across the supported extractors;
- copy-paste integrity of any URL or e-mail address a change touches: no pieces
  sharing one visual line, and a wrapped address reassembles exactly
  (`make links`);
- link-annotation action types after any change that emits a link
  (`make annotations`) — no other suite can see this one;
- derived PDF document metadata after any change to it, on **both** build paths
  (`make metadata`), covering the precedence rule on each path as well as the
  derived value;
- unsupported-engine error;
- every option's accepted and rejected values, including the error naming the
  accepted values, and rejection reported exactly once;
- any user-facing template a change publishes or edits: one added to the
  manual's "Complete examples" chapter needs a `manual-example-*.tex` fixture in
  the same change, or `make lint` fails — see "Documented templates are
  compiled" below;
- the release archive after any change to the Work's file set or to
  `build.lua`'s packaging configuration (`make ctan-lint`) — see "CTAN packaging
  lint" below;
- the documented calibrated values after any retune of a spacing token, the type
  scale, or a derived metric (`make lint`) — see "Token-value lint" below;
- all affected classes after changes to a shared package;
- tagged and untagged output after changes to tagging or shared packages; and
- bibliography sorting and field precedence after `careerdossier-biblatex.sty`
  or Biber-facing changes.

Example extraction command:

```bash
make resume

pdftotext build/examples/resume-english.pdf \
  build/resume-english.txt
```

Inspect the output for logical reading order.

## Spacing tokens

### Spacing tokens: reporting a value is not rendering a gap

A spacing token reaches the page only where it wins a maximum. `\addvspace`
collapses two adjacent claims to the larger one, so a token that is smaller
than its neighbor everywhere a fixture happens to look contributes nothing
there — and a fixture that prints the token with `\TYPE` still records a
difference when the ratio changes. Its baseline moves, and the test looks like
it is working.

That is not hypothetical. `resume-entry-edges` exists to assert entry and list
boundary composition and printed `\CDossierRecordEntryAboveSkip`, but every
entry in it had a body, and that token only wins a maximum between two
_bodiless_ entries. When issue #206 moved the ratio, only the echoed number
changed. The unreachable-token condition issue #204 exists to prevent was
reproduced inside the test written to catch it.

So each public spacing token must be rendered by at least one committed
fixture, and the table below records which. Extend the fixture named there when
you retune a ratio, and add a row when you add a token. `make lint` fails when a
token `careerdossier-tokens.sty` allocates with `\skip_new:N` has no row, or a
row names a token the source does not allocate; it checks that the two name the
same tokens, not that the named fixture renders the token.

| Token                                 | Rendered by                                      | At the boundary                     |
| ------------------------------------- | ------------------------------------------------ | ----------------------------------- |
| `\CDossierSharedHeaderNameGapSkip`    | `components-headerstack`                         | header line 1 → line 2              |
| `\CDossierSharedHeaderMetaGapSkip`    | `components-headerstack`                         | header line 2 → line 3              |
| `\CDossierRecordHeaderBelowSkip`      | `resume-header-edges`                            | header stack → first ruled section  |
| `\CDossierRecordSectionAboveSkip`     | `resume-entry-edges`                             | entry → next section heading        |
| `\CDossierRecordSectionRuleGapSkip`   | `resume-entry-edges`                             | heading baseline → section rule     |
| `\CDossierRecordSectionBelowSkip`     | `resume-entry-edges`                             | section rule → first entry          |
| `\CDossierRecordSubsectionAboveSkip`  | `resume-subsection-edges`, `cv-subsection-edges` | entry → subsection heading          |
| `\CDossierRecordSubsectionBelowSkip`  | `resume-subsection-edges`, `cv-subsection-edges` | subsection heading → entry or list  |
| `\CDossierRecordEntryAboveSkip`       | `resume-entry-edges`                             | bodiless entry → bodiless entry     |
| `\CDossierRecordEntryGapSkip`         | `resume-entry-edges`                             | entry heading → prose body          |
| `\CDossierRecordListEdgeAboveSkip`    | `resume-entry-edges`                             | entry heading → bullet list         |
| `\CDossierRecordListEdgeBelowSkip`    | `resume-entry-edges`                             | bullet list → next block            |
| `\CDossierRecordItemSepSkip`          | `resume-entry-edges`                             | bullet → bullet                     |
| `\CDossierRecordParSkip`              | `resume-entry-edges`                             | every paragraph boundary            |
| `\CDossierProseHeaderBelowSkip`       | `statement-prose-edges`                          | header stack → first section        |
| `\CDossierProseSectionAboveSkip`      | `statement-prose-edges`                          | paragraph → section heading         |
| `\CDossierProseSectionBelowSkip`      | `statement-prose-edges`                          | section heading → paragraph         |
| `\CDossierProseSubsectionAboveSkip`   | `statement-prose-edges`                          | paragraph → subsection heading      |
| `\CDossierProseSubsectionBelowSkip`   | `statement-prose-edges`                          | subsection heading → paragraph      |
| `\CDossierProseParSkip`               | `statement-prose-edges`                          | paragraph → paragraph               |
| `\CDossierLetterHeaderBelowSkip`      | `letter-block-edges`, `components-headerstack`   | header stack → date line            |
| `\CDossierLetterParSkip`              | `letter-block-edges`                             | paragraph → paragraph               |
| `\CDossierLetterRecipientLineGapSkip` | `letter-block-edges`                             | recipient line → recipient line     |
| `\CDossierLetterBlockSkip`            | `letter-block-edges`                             | letterhead block → letterhead block |
| `\CDossierLetterBodyAboveSkip`        | `letter-block-edges`                             | salutation → body                   |
| `\CDossierLetterBodyBelowSkip`        | `letter-block-edges`                             | body → closing                      |
| `\CDossierLetterSignatureGapSkip`     | `letter-block-edges`                             | closing → signature name            |

Two kinds of fixture are _not_ in that column, and neither is a substitute.

`tokens-scale`, the four `tokens-*-defaults`, and `tokens-invariants` echo
values and compare them to one another. Pinning resolved values and their
ordering is a legitimate contract on its own — it is what catches a ratio
changed by accident — but it answers a different question, so a token covered
only there is untested. The same holds for a traced `\addvspace`:
`components-headerstack` and `statement-headerstack` intercept it to record
_which_ token the header stack selected and how many times, which is a claim,
not a rendered gap. Both fixtures keep those traces; `components-headerstack`
adds composed heights alongside them.

`tests/layout/` renders rather than reports, but it asserts page counts,
overfull boxes, furniture, media box, and widow/orphan behavior — not token
gaps. Its one gap comparison, `letter-blank-fields`, compares two builds of one
letter and names no token value except the signature gap's floor. A spacing
change of a grid step or two moves nothing it looks at. It is
corroboration when a retune flips a page count, not a per-token instrument.

Verify a new shape by perturbing the ratio and rebuilding — do not assume it
from the token's definition. Perturb _downward_ where the token allows it:
raising a token that currently loses its maximum can make it win, which reports
coverage the committed values do not have. For a token whose default is `0.00`
only the upward direction exists, and the reading is then "any non-zero value
renders", not "this gap is on the page today".

### Structural gap and visible gap are different numbers

The matrix above proves each token _renders_. It does not say how much white a
reader sees, and those are different quantities:

```text
visible white = structural gap + interline glue
interline glue = baselineskip - depth(previous box) - height(next box)
```

The tokens own the structural gap exactly — that is what
`statement-section-gap` asserts. **No token can reach the interline term**, and
it is not symmetric around a heading: a heading box is tall and shallow, so it
starves the gap above itself and hands it back below. Measured on the statement
class at 12 pt, the section pair is 2.33:1 in tokens and 1.32:1 in visible
white. A conclusion about hierarchy drawn from the token ratio alone will be
wrong by roughly that much.

```bash
make review-spacing   # tests/spacing/report.sh, then report-pages.sh
```

Both gaps, every boundary, four classes, 10/11/12 pt. It is a report, not a
gate: no assertion, no baseline, and it is not part of `make check`.

It also prints the comparison between record and prose section headings
(#420), and writes it to `build/spacing/section-alike.tsv`. Both fixtures
measure the same two heading texts, `Experience` (a descender) and
`Research Vision` (none), because the prose white below a heading depends on its
glyphs and the record rule-to-body white does not. Each row says `within` when
the record white lies inside the prose band and within one grid step of its
midpoint, the tolerance `ARCHITECTURE.md`, "Record and prose section
headings render alike", states. Otherwise it says `OUTSIDE`. The run does not
fail on `OUTSIDE`.

**Two measures of "white" exist, and they disagree on ratios.**
`pdftotext -bbox` reports each word as the font's full **em-box**, not glyph
ink — at 12 pt body that box is 15.97 pt tall against 14.5 pt of leading, so
consecutive lines in one paragraph overlap and the tool reports **−1.53 pt**. A
negative gap is the tell that a figure came from it. The node-level measure
this harness uses takes TeX's line boxes, which bound the glyphs actually
present. Both are legitimate — use `pdftotext -bbox` for extraction and
reading-order work, because it is the extractor's own view, and the node
measure for typographic judgements. **Whichever you use, record which one
produced the number.** #206's figures were labeled "ink to ink" and were not,
and the mislabeling survived two releases because no measurement script was
committed to check them against.

## Running the harness

`make check` runs every suite this file describes: the lints, the module
regression suite, extraction, smoke, layout, the focused BibLaTeX/Biber
fixture, the link copy-paste, default-path metadata, and link-annotation
suites, the tagged-structure fixtures, and the example property test. "The full
run, and the serial path" below says when it runs only the lints. It is
optional: the required checks CI runs are the gate (`CONTRIBUTING.md`, "What
actually gates a merge").

`CONTRIBUTING.md`, "Local builds", says how a target relates to its CI job, and
"CI expectations" says when CI skips one.

### The full run, and the serial path

`make check` runs its twelve targets four at a time — about four minutes on the
maintainer's machine where `check-serial` takes seven, as orientation rather
than a figure to plan around. A push does not need it: CI's required checks are
the gate (`CONTRIBUTING.md`, "What actually gates a merge"). `AGENTS.md`,
"Commands", says when the full local run, `make check FULL=1`, is due. Set the
worker count with `JOBS`, or take the deterministic path instead:

```bash
make check                     # the full run: twelve targets, four at a time
make check JOBS=2              # fewer workers
make check-serial              # one target after another
```

`check-serial` dispatches exactly the same targets in the same order and is
worth reaching for when a parallel run reports something surprising: it removes
scheduling as a variable in one command. `check-parallel` survives as an alias
of `check`.

On a docs-only change, `make check` dispatches only the `Makefile`'s
`DOCS_ONLY_TARGETS`, the lint targets, because no TeX suite can fail on such a
change (#603). The change is the working tree against its merge base with
`origin/main`: what is committed since, staged, unstaged, and untracked.
Docs-only means the same here as in CI (`CONTRIBUTING.md`, "CI expectations").
A scoped run names the changed paths before dispatch and
closes with `NOT a full run`, so its transcript cannot pass for a full one.

```bash
make check FULL=1              # every target, whatever the change touches
```

Every other change runs every target, and so does a change that cannot be
classified: no `origin/main`, not a git checkout, or a git error. A stale local
`origin/main` can only widen the diff, so it can only cause a full run.
`check-serial` is never scoped.

Four is the default because it is the fastest value measured green. The
`Makefile` header, where `JOBS` is defined and defaulted, owns that answer and
the standing of `JOBS=8` — which is **unmeasured rather than barred**, so
`make check JOBS=8` is a supported thing to run on hardware with the cores for
it. Neither question is answered here.

The driver is `tests/check-parallel.sh`; "The parallel run" below says how it
works and what it asserts beyond running the same targets.

### Scoping a suite while you iterate

A suite that only runs whole is a suite you pay for whole. A failure in the
fiftieth of fifty-four layout fixtures used to cost the forty-nine compiles
ahead of it — the whole suite's wall time to learn one thing — and that cost is
what pushes a development loop toward guessing instead of checking.

Five targets take an optional selector:

```bash
make regression TEST=base-diagnostics
make smoke FIXTURE=bad-medium
make layout FIXTURE=resume-two-page
make extract-test FIXTURE=statement
make tagging FIXTURE=cv-subsection
```

`TEST` is passed through to `l3build check <name>` and is an exact test name.
`FIXTURE` is a shell glob matched anywhere in a fixture's basename, so a plain
word behaves as a substring search (`bad-medium` selects four smoke fixtures)
and a wildcard anchors it (`FIXTURE='resume-*'`). List the names without
compiling anything:

```bash
tests/layout/run.sh --list
tests/layout/run.sh --list two-page
```

Four properties make this safe to trust:

- **With no selector, a suite runs whole.** `make check` and every CI job that
  runs invoke the suites unscoped. Which suites run at all is a separate
  question, which "The full run, and the serial path" above answers.
- **`make check` never takes a selector.** `make check` and `make check-serial`
  run every suite unfiltered even when `TEST` or `FIXTURE` is on their command
  line or left exported in the shell, so a leftover filter cannot turn the full
  run into a partial one that still ends "All suites passed."
  `tests/check-parallel.sh --self-test` asserts it for both paths.
- **A selector that matches nothing fails the run.** Every assertion these
  suites make is made per fixture, so a run that selected no fixture passes all
  of them — "0 fixtures, all passed" and "the suite is clean" print the same
  thing otherwise.
- **A scoped run says so.** Its closing line carries the filter, the count, and
  `NOT a full run`, so a filtered transcript cannot be pasted into a PR as
  evidence of a full one.

Scoping is a development-loop convenience and nothing more. CI's required
checks, which run every suite unscoped, are the gate, and a scoped run is never
evidence of a full one in the PR body. Before a push, run the local checks that
`AGENTS.md`, "Commands", lists as the pull request gate.

`make tagging` is the one whose selectable unit is not the `.tex` file but the
fixture **group**: `resume`, `cv-subsection`, `biblatex-ua2`. A group is a base
fixture plus the companions that assert nothing on their own — `-untagged`,
which exists to be compared against the tagged build, and `-ua2`, which shares
the group's `-body.inc` so a veraPDF verdict describes the output the structural
checks assert on. Selecting those separately would let a run assert less than it
appears to. `tests/tagging/run.sh --list-units` prints the groups, and
`--list` the names a pattern matches.

That suite also has gates that can be unavailable (veraPDF, MuPDF, Biber,
PDFKit). A scoped run that selects a group whose only path is behind a missing
gate reports it under `SELECTED BUT NOT RUN` rather than letting "not selected"
and "selected, checked nothing" print as the same blank space.

`tests/lint/run-fixture-filter.sh` holds this contract to account and runs in
the `lint` slot; see "Fixture-selection lint" below.

### Running one suite's fixtures concurrently

Scoping helps when you know which fixture you care about. When you need the
whole of a long suite — before a push, or when the failure could be anywhere —
`smoke`, `layout`, and `tagging` take `JOBS=N` and run that many of their own
fixtures at once:

```bash
make smoke JOBS=4
make layout JOBS=8 FIXTURE='resume-*'
```

**With no `JOBS` nothing changes.** Each runs exactly the fixtures it ran
before, in the same order, with byte-identical output. CI's `smoke`, `layout`,
and `tagging` jobs take the concurrent path instead, one fixture per core, and
each job log ends with the accounting line that shows every fixture ran once.

`JOBS` composes with `FIXTURE`, and it composes with `make check` — but the two
layers multiply, so `check` pins the inner one to 1 and you raise it
deliberately:

```bash
make check JOBS=4 INNER_JOBS=2
```

That pinning is why making `make check` parallel did not quietly quadruple the
process budget along with it.

"Fanning out inside a suite" below is canonical for the measured speedups, the
shared dispatcher, and the accounting assertion that makes a concurrent run
safe to believe.

### Running under a restricted sandbox

`tests/extraction/run.sh`, `tests/bibliography/run.sh`, and
`tests/tagging/run.sh` need a writable per-user temp directory, and
`tests/tagging/run.sh` additionally needs one veraPDF's JVM can reach. Denied,
they fail in this file's characteristic way — a verdict about work that never
happened. Each source carries the full diagnosis in comments at the repair site.

The same failure mode governs LuaLaTeX itself: where luaotfload cannot write its
font cache, fontspec falls back to `nullfont` and every document typesets empty,
so a sweep or suite reports a clean result it never measured. Every runner that
compiles therefore starts with the glyph guard, `fanout_warm_fonts` in
`tests/lib/fanout.sh`: one small build that must typeset real glyphs before any
fixture compiles, on the serial path as well as the fan-out path (#693). A
failed or `nullfont` guard build stops the suite with a `fanout:` message
before it compares anything. Outside those runners, suspicious speed or an
implausibly clean arm is the tell; grep a `.log` for
`not loadable: metric data not found` before believing it, and never regenerate
a baseline from such a run.

### The parallel run

`tests/check-parallel.sh` dispatches `CHECK_TARGETS` across workers, captures
each to `build/check-parallel/NN-<target>.log`, and replays them in `Makefile`
order. It accounts for every dispatched target, warms the font cache, and gives
each worker its own biber cache. Under its scope line it prints a `toolchain:`
line naming the LuaLaTeX engine and the TeX Live release it ran, on a docs-only
run too, so a local result can be compared with CI's `toolchain-record`. A
docs-only run skips the two cache proofs, which none of its targets needs. The
driver dispatches every target with `TEST` and `FIXTURE` emptied, as
`check-serial` empties them for its prerequisites, so a leftover filter never
narrows the full run (#692). `--self-test` drives its seven committed controls;
the sixth pins that only a docs-only verdict, with no `FULL=1`, narrows the run,
and the seventh dry-runs both paths with a sentinel filter on the command line,
in the environment, and in `MAKEFLAGS`. The `Makefile`
header owns why `JOBS` defaults to 4.

### Fanning out inside a suite

`tests/lib/fanout.sh` is the shared fan-out `smoke`, `layout`, and `tagging` use
for `JOBS=N` over their own fixtures, with the same per-fixture accounting. The
two layers multiply, so the driver passes every target an explicit `JOBS` and
only `INNER_JOBS=N` raises the product.

CI's `smoke`, `layout`, and `tagging` jobs run this path with
`--jobs "$(nproc)"` (#631); the local targets stay serial without `JOBS`. On
the standard runner `nproc` printed 4. Against the serial run 42081335342, run
42114379810 took the test steps from 172 s to 74 s (`smoke`), 122 s to 45 s
(`layout`), and 62 s to 30 s (`tagging`), and the run's wall clock from 269 s
to 159 s. Each job dispatched and completed as many units as its runner's
`--list-units` prints: 130, 58, and 13.

### Log inspection

After compiling, inspect logs for:

- LaTeX errors;
- undefined control sequences;
- emergency stops;
- overfull boxes;
- missing glyphs;
- font substitutions;
- unresolved references.

Not every warning must become a failing CI check immediately. First determine
whether it is meaningful and stable enough to enforce.

### Visual verification

When layout changes:

- inspect the affected PDFs, including rendered pages and any clipping;
- compare them with the current baseline;
- check page breaks;
- check long links and contact lines;
- check print and grayscale behavior;
- attach or link a preview in the pull request.

Render each example to PNG and inspect it after meaningful changes. Include
narrow and long values, multiple pages, long organization names, long URLs, and
accents. Check clipping and overlap; broken bold/italic; orphan headings;
awkward page splits; rules extending into text; contrast; and 200–400% zoom.
No suite compares rendered pages automatically, so this inspection is the check.

## The suites

What each suite that compiles a document covers, with the manual procedures
that extend the extraction suite beside it. The two lint members of
`CHECK_TARGETS` are under "The lints". Read the named runner for what it
asserts.

The `layout`, `links`, `bibliography-test`, and `example-test` runners first run
the checks that no committed fixture breaks over small synthetic inputs, through
`tests/lib/control.sh`. Each such check gets one input that is clean and one
that breaks its property, and a check that accepts the broken one fails the
suite. The checks that TeX itself makes, in `tests/layout/header-token-sizes.inc`
and the bibliography's token fixtures, run a second time in the document with
their property broken.

### Module regression suite (l3build)

`make regression` — `l3build check` over `tests/regression/`, one `.lvt` source
and committed `.tlg` baseline per module. API behavior, option values,
diagnostics, grouping, and load order. `TEST=<name>` runs one.

Every test runs with expl3's declaration check on:
`tests/regression/support/regression-test.cfg`, which l3build's
`regression-test.tex` reads in each test, calls
`\debug_on:n { check-declarations }`. A test then fails when the code it runs
sets an undeclared variable or mixes a local and a global assignment, and a
deprecated kernel function warns inside the recorded log. `debug-declarations`
is the control: it records both errors, so it fails if the file stops being
read (#870).

### Smoke suite

`make smoke` — `tests/smoke/run.sh` compiles every supported document and
asserts every required failure path. The runner's `cases` list says which
fixture must compile and which must fail, with the diagnostic it must print;
the names only describe the case. `manual-example-*.tex` compiles the manual's
published templates verbatim.

### Layout stress suite

`make layout` — `tests/layout/run.sh` compiles the stress fixtures and asserts
page-level properties: no overfull boxes, correct furniture and folios,
`two-page` fixtures actually spanning two pages, no split hyphenated word
across a break, and the page-fill floor; `tests/layout/assertions.txt` names
the fixtures each assertion covers. `tests/layout/page-fill.awk` reads the
page-fill figures from the log, and `page-break-check.awk` reads the word
positions `pdftotext -bbox` prints. `keep-together` fixtures also assert that no
heading is stranded and that no split list leaves a single typeset line on a
page; `list-remnant.awk` counts a lone item's lines from the hanging indent its
continuation lines start at. `letter-blank-fields` is built a second time with
`date`, `salutation`, and `closing` blank, and the runner checks from
`pdftotext -bbox` positions that a blank date or salutation gives its place to
the next line, and that a blank closing leaves the name one signature gap below
the closing line's place (#689).

The furniture is checked against the medium a fixture's class options name, in
its `\documentclass[...]` or, for a wrapper, a `\PassOptionsToClass` before the
`\input` of the fixture it wraps; with none it is `screen`, the default (#327).
A file name says nothing about it. Every fixture that asserts the folio and
running header pins `medium=print`, and each `*-default-two-page` fixture is
the body its `*-screen-two-page` wrapper reuses, so the default and the explicit
`screen` are both checked for every class.

One fixture here declares `\DocumentMetadata{tagging=on}`, sharing its body with
an untagged twin: `resume-keeptogether-listguard-wrapped` asserts that both
build paths take the same page break, which is a pagination input neither the
tagging suite (structure) nor the regression suite (untagged) can see.
Pagination parity is the only reason to put a tagged fixture in this suite.

### Example property test

`make example-test` — `tests/examples/run.sh` builds every `.tex` file under
`examples/` except the two profiles, which are inputs, and checks six
properties, the first five of which the suites already assert on their
fixtures: the build succeeds; the log carries no warning or overfull box
outside the smoke runner's allowlist; Biber's log, where there is one, carries
no `WARN` or `ERROR`; the extracted text is not empty and holds no U+FFFD or
Private Use Area code point; and the PDF carries no `/ActualText`. Sixth, a
second build into another directory is byte-identical to the first. Both builds
run under a fixed `SOURCE_DATE_EPOCH` and a fixed random seed: the seed is what
makes a tagged example reproducible, since tagpdf draws a random namespace
identifier that the date does not fix; the runner's header records the
measurement. It finds the examples on disk, so a new one is checked without
being registered, and every template under `templates/` joins the search
(#280). It takes no baseline from an example, for the reason
`tests/bibliography/run.sh` gives (#319). `make check` dispatches it in place
of `examples`, which only builds (#780).

The same target then runs `tests/examples/blocks.sh`, which tests the
templates' comments as claims about the classes (#280). Each block of a
template is marked `% Required:` or `% Optional:`. The runner copies the
template alone into an empty directory and builds it, then deletes each block
in turn: with an `Optional:` block gone the copy must still build with a clean
log and no stray separator in its extracted text, and with a `Required:` block
gone the build must stop with the error the comment quotes. These are
properties, with no baseline; the error texts are the classes' own messages.
`tests/examples/blocks.sh <pattern>` checks only the templates whose path
contains the pattern.

### Extraction round-trip test

`make extract-test` — `tests/extraction/run.sh` compiles each fixture and
compares Poppler output against its `*.expected.txt` baseline, asserts no
`/ActualText`, fails on a warning or an overfull box in the log that its
allowlist does not name, and on macOS compares Apple PDFKit output against
`*.pdfkit.txt` via `pdfkit-extract.js`. The two extractors keep separate
baselines because they impose different line structure. `make update-baselines`
regenerates both, deliberately; off macOS it names the PDFKit baselines it could
not regenerate.

Poppler goes first because it is the extractor most text pipelines are built
on, and the one every platform, including Linux CI, can run. Its default mode
splits a visual line at a wide horizontal gap, groups the fragments into blocks
by vertical proximity, and orders the blocks with a topological sort — the
family of layout heuristics that resume parsers and text pipelines built on
Poppler, pdfminer, or Tika and PDFBox share. Satisfying it is a proxy for the
parsers an author cannot see, not a statement that it reads the page
correctly.

It is not a gold standard. Measured on 2026-11-06, on a resume page whose
`entrymeta=column` section is followed by an `entrymeta=inline` section (set
through the private components key in a group; `\CDossierSection`'s
`entrymeta` key, #569, is the public form of the same setting, and
`tests/extraction/resume-section-column-first.tex` now pins the
measurement), Poppler's default mode moved the last column entry's dates
and location to the end of the page's text, after the whole inline section.
`pdftotext -raw`, which emits content-stream order, MuPDF's
`mutool draw -F txt`, and Apple PDFKit all read that page in source order. The
toolkit emits every heading's cells in logical order and tags them, which is
why the readers that trust the written order get it right and the one that
rebuilds the page from geometry can get it wrong. The same geometry imposes
the `0.25` floor on the list opening edge (#219): `ARCHITECTURE.md`,
"Dates and right alignment" explains the mechanism and `ARCHITECTURE.md`,
"File responsibilities" records the floor, so this file does not restate
either.

| Extractor                    | Where it runs                                                             | What it stands for                                                                 |
| ---------------------------- | ------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| Poppler `pdftotext`, default | `tests/extraction/run.sh` check 1, every platform; `tests/tagging/run.sh` | the layout-analysis family most parsers share; a proxy, not a judge                |
| Apple PDFKit                 | `tests/extraction/run.sh` check 3, macOS only; `tests/tagging/run.sh`     | the real consumer path behind Preview, Quick Look, Spotlight, and macOS copy-paste |
| MuPDF `mutool draw -F txt`   | `tests/tagging/run.sh` only, in CI                                        | an independent opinion on reading order, on the tagged path                        |
| `pdftotext -raw`             | no suite; a probe                                                         | content-stream order: what the source wrote, with no layout analysis               |

MuPDF already runs in CI through the tagging suite, so adding it here would be
a test-only change if ever wanted. No further extractor enters the tree as a
dependency without the maintainer's approval (`AGENTS.md`, "Ask first").

A fixture whose baseline records page furniture pins `medium=print`, since the
default, `screen`, emits none (#327). `resume-entry-dates-default-medium` shares
its body with `resume-entry-dates-page-furniture` and passes no option. Its
PDFKit baseline is that fixture's with the furniture lines removed. Its Poppler
baseline also moves each page's dates column after its bullets: without the
folio, each page's one entry is the last block on its page, and the last entry
on a page trails its own column (#219).

The comparison performs no Unicode normalization, and must not start. Accented
source written in decomposed form — a base letter plus a combining mark —
reaches the text layer already precomposed, because the shaper composes the pair
into one glyph whose `ToUnicode` entry is the precomposed code point;
`resume-decomposed-name` is written entirely that way and its baseline records
the result. Normalizing the comparison would hide the regression that fixture
exists to catch (#509).

Alongside the comparison, each fixture's text is asserted **well-formed**: no
replacement character (`U+FFFD`) and no Private Use Area code point
(`U+E000`–`U+F8FF`), the properties
[`ARCHITECTURE.md`](../ARCHITECTURE.md#what-ats-friendly-means-and-the-layout-rules-that-follow)
requires of extracted text. The scan runs over the text captured this
run *and* over the committed baselines, because those are different claims — a
baseline regenerated over a defect would otherwise be blessed, and every later
comparison would agree with it. Both baselines are scanned on every platform;
only the PDFKit *capture* is macOS-only.

This is not covered by the log triage. That treats `Missing character` as
fatal, which blocks the route #509 observed, but `Missing character` is a
font-coverage warning and coverage and mapping come apart: a font that has the
glyph and carries a wrong or absent `ToUnicode` entry renders a correct page,
warns about nothing, and still extracts as `U+FFFD` or as a PUA code point.

The scan is a byte-level UTF-8 decode in `awk` (`text_bad_codepoints` in
`tests/lib/text.sh`), not a `grep` byte-range. That is measured, not stylistic:
the `grep` on a maintainer machine (ugrep) reads `[\200-\277]` as the characters
`U+0080`–`U+00BF` rather than as bytes even under `LC_ALL=C`, so a range ERE
matches `U+FFFD` and silently misses every real PUA character. It answers the
three states of that file's contract, so a scan that could not run is reported
as unchecked rather than as clean. Its negative control is control 9 in
`tests/lint/run-text-guards.sh`, which drives it over synthetic bad text and
over both range boundaries on every run — the guard passes on all current
fixtures, which is also what a guard that cannot fire would do (#514).

### Reading-order assertions

Part of the extraction suite: the committed `*.expected.txt` baselines fix the
order in which text extracts, so a reflow that changes reading order fails even
when every character is still present. `ARCHITECTURE.md`, "Text extraction and
tagging", is canonical for what that order must be.

### Real portal acceptance

Manual, unautomated: paste an example PDF into a real applicant-tracking portal
and record the parsed result in the pull request. No runner covers it, and no
results are kept in the tree: the pull request is the record. Any vendor figure
this turns up — a parser size limit, an accepted file type — belongs here, with
the date it was read, because vendors change them without notice.

### Screen-reader reading-order checks

Automated validation cannot confirm that a document *reads* correctly. veraPDF
checks that structure exists and is well-formed; only a screen reader shows
whether decorative rules stay silent and whether headings, entries, and contact
lines arrive in a sensible order.

> **Status: macOS done, Windows outstanding.** VoiceOver passes were performed
> by the maintainer on 2026-07-20 (four fixtures, every item passed) and
> 2026-11-20 (the statement fixture: one item failed on the `9262394` build,
> and a re-listen after its fix found the separator silent; and the three
> `entrymeta` fixtures: the `inline` separator was announced and the `leader`
> fill was not, and a re-listen after its fix found the separator silent);
> results below. The NVDA pass has not been run.

**macOS / VoiceOver (⌘F5), macOS 15.7.5 — performed 2026-07-20, Preview.**
Read top to bottom with `VO`+`→` over all four tagged fixtures.

- [x] headings announced as headings, in source order;
- [x] list items announced as list items;
- [x] the contact line announced as one coherent run — no merged words, no
      character-by-character spelling (the issue #72 regression stays fixed);
- [x] links announced as links;
- [x] horizontal rules and separators **not** announced;
- [x] the `cv` running header (`<name> -- Curriculum Vitae`) and its folio
      **not** announced on page two; and
- [x] the `academic-letter` repeated footer and `Page N of M` folio **not**
      announced on either page.

**Every artifact-suppression check passed.** Decorative and repeated page
furniture is silent to VoiceOver on all four profiles, which is the property
tagging was added to provide.

One behavior was observed and judged acceptable rather than defective. A
sentence ending in a link is announced in three parts — the leading prose, then
the link, then the final period as "period". For example, *"This page also
contains a meaningful academic-letter link."* reads as
`This page also contains a meaningful` / `academic-letter link` / `period`.

That split is the structure working correctly, not failing: the `/S /Link`
element genuinely is a separate node, and VoiceOver announces the trailing
period as its own run because it is a short isolated text run following that
node. HTML behaves the same way for `<a>…</a>.` — the split marks where the
link stops, which is information a listener needs. Merging the period into the
link would misreport the link's extent. No change is warranted.

> **Note:** the VoiceOver pass above covered the CV folio in its previous
> `Page N` wording. The folio now reads `Page N of M`. Its artifact marking was
> re-verified programmatically, and on 2026-11-20 (macOS 15.7.5, Preview) the
> maintainer re-listened to `cv.pdf` page two, built by `make tagging` at
> commit `9262394`. The running header and the `Page N of M` folio were **not**
> announced, which closes this note.

**macOS / VoiceOver (⌘F5), statement fixture, macOS 15.7.5 — performed
2026-11-20, Preview.** The statement fixture (`tests/tagging/statement.tex`)
arrived after the 2026-07-20 pass, and its headings use the kernel's
sectioning machinery rather than the shared display primitive, so its
structure tree differs from the four above. Read top to bottom with `VO`+`→`,
as above, over the PDF `make tagging` built at commit `9262394`
([issue #274](https://github.com/amirhs1/CareerDossierTeX/issues/274)).

- [x] headings announced as headings, in source order;
- [x] no list announced — the fixture contains none;
- [x] the contact line announced as one coherent run — no merged words, no
      character-by-character spelling. The ORCID is read in four-digit
      groups, which was judged acceptable;
- [x] links announced as links;
- [ ] **failed:** horizontal rules and separators **not** announced. On the
      `9262394` build, VoiceOver announced "vertical line" between
      "Application for Faculty Role" and "Application ID: APP-104". The
      separators on the contact line were not announced. Fixed in
      [PR #760](https://github.com/amirhs1/CareerDossierTeX/pull/760)
      ([issue #759](https://github.com/amirhs1/CareerDossierTeX/issues/759));
      see the re-listen below;
- [x] the running header (`<name> -- <running-title>`) **not** announced on
      page two; and
- [x] the `Page N of M` folio **not** announced on either page.

**One item failed, and has since been fixed.** On the `9262394` build, the
application line's separator was announced. The cause was that one structure
element held both parts of the line, so the separator's artifact sat inside
it. [PR #760](https://github.com/amirhs1/CareerDossierTeX/pull/760) gave each
part its own element
([issue #759](https://github.com/amirhs1/CareerDossierTeX/issues/759)).

**Re-listen after the fix — 2026-11-20.** The maintainer listened again to the
statement fixture's PDF, built by `make tagging` from the fix branch
`fix/statement-separator` at commit `fe4d54e`. That commit's classes,
packages, and statement fixture are identical to the merged code. Asked
whether the separator stayed silent, the maintainer answered "Yes, it was
silent". The macOS version and the viewer for this listen were not stated.
The re-listen covered the application line's separator only: the other six
items were not re-judged on this build.

**macOS / VoiceOver (⌘F5), entry-heading joins, macOS 15.7.5 — performed
2026-11-20, Preview.**
`entrymeta=inline` and `entrymeta=leader` arrived after the 2026-07-20 pass.
The maintainer listened to three PDFs that `make tagging FIXTURE=entrymeta`
built at commit `27a19f7`:
`resume-entrymeta-inline.pdf`, `resume-entrymeta-leader.pdf`, and
`resume-section-entrymeta.pdf`, whose Education section is `inline` and whose
Experience section is `column`
([issue #767](https://github.com/amirhs1/CareerDossierTeX/issues/767)). In
each, one `text` structure element held a whole heading line, so the join's
layout artifact sat inside it. As heard, from the maintainer's transcripts:

- **announced:** the `inline` separator, at every place listened to:
  "Engineer, vertical line, 2024 to 2026", "Example Labs, vertical line,
  Toronto", and "Example Services, vertical line, Ottawa" in the inline
  fixture; "PhD, Physics, vertical line, 2012 to 2016", "Example University,
  vertical line, Toronto", "MSc, Physics, vertical line, 2010 to 2012", and
  "Example Institute, vertical line, Ottawa" in the section fixture;
- **not announced:** the `leader` fill, at every place listened to:
  "Engineer, 2024 to 2026", "Example Labs. Toronto.", and "Example Services.
  Ottawa." in the leader fixture, and the leader before "Remote", whose title
  and location were already separate elements;
- **not announced:** the contact line's separators, in all three; and the
  `column` headings of the section fixture ("Engineer, 2024 to 2026",
  "Associate Engineer, 2022 to 2024"), whose join has no mark.

The separator failed checklist item 5. The leader passed it, although it sat
inside one element exactly as the separator did, so that structure is not
always heard. [Issue #767](https://github.com/amirhs1/CareerDossierTeX/issues/767)
gives each heading cell its own element under every `entrymeta` value, which
`tests/tagging/artifact-straddle.pl` now checks for these fixtures.

**Re-listen after the fix — 2026-11-20, macOS 15.7.5, Preview.** The
maintainer listened to the same three fixtures, built by `make tagging
FIXTURE=entrymeta` at commit `6fe2739`. There each heading cell is its own
`text` element ([PR #769](https://github.com/amirhs1/CareerDossierTeX/pull/769)),
and a location with no organization has no leader before it
([PR #770](https://github.com/amirhs1/CareerDossierTeX/pull/770)). As reported:

- **not announced:** "vertical line", at any of the seven `inline` places;
- **not announced:** the `leader` fill;
- **changed:** VoiceOver reads each cell of a heading as its own item: the
  title, the dates, the organization, and the location. Before the fix, the
  title and the dates were one item, and the organization and the location
  another.

Two other structures were built for this listen and not committed: one `text`
element per line with each cell a `Span` inside it, and one with the title as
the line's own text and the dates a `Span` inside it. VoiceOver read the cells
of both as separate items too, and announced neither the separator nor the
leader. So one item per line came only with the structure under which the
separator was announced. The per-cell structure is kept: a listener hears
every cell, in order, and no separator.

**Windows / NVDA — deferred.** This project has no Windows machine and CI has no
Windows runner, so the NVDA pass is platform-deferred rather than complete. The
checklist is identical to the VoiceOver one, read with NVDA in Adobe Acrobat
Reader (browse mode, `↓` through the document). Anyone on Windows can run it and
record the result here; until then the release must not claim a Windows
screen-reader result. Tracked in
[issue #96](https://github.com/amirhs1/CareerDossierTeX/issues/96).

VoiceOver and NVDA differ in how they consume the structure tree, so the macOS
result above is evidence rather than proof. One screen reader passing does not
establish that both will.

### Link copy-paste integrity suite

`make links` — `tests/links/run.sh` asserts a URL or e-mail address never picks
up extraction whitespace inside a visual line and reassembles exactly when it
wraps, reading `pdftotext -bbox` coordinates via `link-token-check.awk`.
Fixtures declare `% LINKTOKEN:` and optionally `% LINKEXPECT: split` for a
negative control. `ARCHITECTURE.md`, "Copy-paste integrity", is canonical
for the extractor behavior behind it.

### Default-path metadata suite

`make metadata` — `tests/metadata/run.sh` checks derived PDF catalog metadata on
the default (untagged) path and, for `/Title` and `/Author`, on both paths. The
two paths hand the string to different writers, so a value correct on one can be
wrong on the other with nothing logged. `/Lang` needs a suite of its own because
it is written by a different mechanism at a different time, and is the only
field that depends on package load order.

Two other suites cover the rest of the metadata. The regression pair
`tests/regression/metadata-pdfmeta` pins how `careerdossier-metadata.sty`
derives each value and when it leaves a document's own value alone, and reads
no PDF; whether `/DisplayDocTitle` reaches the catalog is asserted by
`tests/tagging/run.sh`.

### Link-annotation suite

`make annotations` — `tests/annotations/run.sh` asserts every link annotation
carries a `/S/URI` action and never a `/S/GoToR` remote-PDF one. The page, the
extracted text, and the `links` invariant all stay correct when this is wrong,
so no other suite covers it.

### Tagged-PDF suite

`make tagging` — `tests/tagging/run.sh` builds each fixture tagged, untagged,
and as a `-ua2` variant, compares structure against `*.structure.txt` and
extracted text against `*.mupdf.txt`, runs a three-extractor matrix, and
validates UA-2 with veraPDF. `structure-text.pl` does the structure dump.
The five profile fixtures pin `medium=print`, because their continuation
furniture is what they assert; `resume-default-medium` builds the resume body
under the default `screen` (#327) and asserts that neither page carries a folio
or running header, that page two holds no text artifact, and that its structure
is the resume's. Its Poppler text reorders each page's last entry, for the
reason the extraction suite's `resume-entry-dates-default-medium` gives.
Reports land in `tests/tagging/reports/`, never committed. The per-PR CI job
skips the veraPDF gate; a weekly `verapdf-scheduled` workflow runs it.

### BibLaTeX/Biber fixture

`make bibliography-test` — `tests/bibliography/run.sh` checks Biber sorting and
rendered identifier precedence over `publications.bib`, plus the
missing-`\addbibresource` diagnostic. It needs Biber: without it the suite fails
with a message that names Biber, and never skips.

`doi-hyphen-break.tex` wraps a DOI inside the identifier and asserts that the
joined default-mode extraction equals the database's `doi` field, which
`doi-hyphen-break.expected.txt` holds verbatim; `--update` never rewrites it,
because no extraction is a source for it. A wrap guard reads the `-layout` text
first and fails the fixture by name if the DOI stops wrapping, since an
unwrapped DOI would pass without exercising the break.

It also owns the two author-highlighting fixtures over `highlight-names.bib`.
`highlight-multiword.tex` asserts the **bold run** rather than the extracted
text, because a name part that failed to match renders identically and differs
only in weight; its undeclared second author is the negative control against a
matcher that bolds everything. `highlight-unmatched.tex` asserts that a
declaration matching nothing warns and names itself. The bold-run assertion
reads font switches and so needs `mutool`, which the run skips and reports when
absent; CI installs `mupdf-tools` in this job so it is always performed.
`tests/regression/biblatex-profile.lvt` covers the matching itself and needs no
toolchain — put a new name-shape there, and reach for these two only when the
question is what reached the page.

### Documented templates are compiled

A documented template is a promise that the code in it runs. Every complete
document in the manual's "Complete examples" chapter needs a matching
`tests/smoke/manual-example-*.tex`, and `tests/lint/run-manual-examples.sh`
fails when one is missing, orphaned, or has drifted from the published text.

## The lints

`make lint` — `tests/lint/run.sh` and its sibling scripts, all in one
sub-second slot. Every one reads text and needs no TeX, which is why CI runs
them on a bare runner. `LINTS` in the `Makefile` lists them in the order they
run. A red lint does not stop the run: every lint runs, then `make lint` names
each red one under `Red lints:` and fails (#781). `tests/lint/fixtures/` holds
each lint's own self-test fixtures and is canonical for that set; they are lint
input, never compiled, and not part of the Work.

### Option lint

`tests/lint/run.sh` — every choice-valued public option must pair a
`\msg_new:nnnn { <module> } { unknown-<key> }` with a `<key> / unknown .code:n`
sub-key in the same `\keys_define:nn` block and file. LaTeX enforces neither, so
omitting the sub-key degrades the error silently. `.choices:nn` is the only
supported way to declare such an option, because a hand-rolled `\str_case:nnF`
list is invisible to this lint.

The shared class options are declared by generators in
`careerdossier-base.sty` (#266). The lint checks each generator body as a
template whose module is `{ #1 }`, and counts each call in a class as that
class declaring every key of the generator. A call must name the module the
file's name implies and the key path the file's `\ProcessKeysOptions`
processes, name a generator that exists, and not sit beside a hand-written copy
of a key it declares. Last, for each generated key, the lint compares the
generator's accepted values with those of the package that owns the behavior,
in order; `paper` has no owning package.

An option's help text is written more than once too (#780): in its
`unknown-<key>` message, and as a `'<key>' (<values>)` summary in each
`unknown-option` message that offers it. The lint compares those copies: a
generated key's `unknown-<key>` body with the owning package's, word for word;
each `unknown-<key>` body with the key's accepted values; and each
`unknown-option` summary with the `.choices:nn` list, in order, and with the
options the file processes. Where the message's first line lists the options'
names, it must name the same ones in the same order.

### Version-declaration lint

`tests/lint/run-version-declarations.sh` — every file of the Work declares
itself once, and no baseline records a version, so a bump missing one file
passes every suite. Five checks over `manifest.txt` and the root sources:
existence, parseable triples, identical `{date} {version}` pairs, declared name
equal to basename, and the same file set on both sides.

### Fixture-selection lint

`tests/lint/run-fixture-filter.sh` — asserts each runner's `--list-units` covers
its `--list` exactly and that the `Makefile` can reach the `--jobs` path. A
runner whose fan-out dispatched a subset would report a clean run of something
other than the suite.

### Fixture-header lint

`tests/lint/run-fixture-headers.sh` — every fixture's first line names the file
(#534). A fixture is a `.tex`, `.inc`, or `.lvt` file under `tests/`, tracked
or untracked but not ignored, outside `tests/lib/` and `tests/lint/fixtures/`.
One rule covers all three extensions, because a comment writes nothing to the
log, so a self-naming first line cannot move a `.tlg`. The lint checks that a
header names its file, not whether its reason is any good.
`tests/lint/fixture-headers-backlog.txt` declares the fixtures that did not name
themselves when it landed, each with a reason. The lint keeps that list
shrinking: an undeclared unnamed fixture, an
entry with no reason, a stale entry, an entry whose fixture now names itself,
and more entries than its `FROZEN AT` line each fail. One committed control
per verdict runs the same check over `tests/lint/fixtures/header*`.

### Name-coverage lint

`tests/lint/run-name-coverage.sh` — every public name the Work defines appears
in a regression test (#694). A public name is a `CDossier` or `MakeCDossier`
name outside a TeX comment in a `.sty` or `.cls` file of the Work, the set
`tests/lint/run-manual-names.sh` holds the manual to. A regression test is a
`tests/regression/*.lvt`, tracked or untracked but not ignored, with the
`tests/regression/support/` files it inputs, and a name counts when it appears
there outside a comment. The lint checks that a test names each public name,
not what the test asserts about it.
`tests/lint/name-coverage-backlog.txt` declares the names that had no test when
it landed, each with a reason, and the lint keeps that list shrinking by the
same five verdicts as the fixture-header backlog. `--list` prints every name it
checks, marked `tested` or `backlog`. One committed control per verdict runs
the same check over `tests/lint/fixtures/name*`.

### Markdown anchor lint

`tests/lint/run-markdown-anchors.sh` — every `file.md#anchor` link in the tree
resolves to a real heading.

### Prose section pointer lint

`tests/lint/run-prose-pointers.sh` — every citation of a heading names a file
that exists and a heading it actually has, in one of the two forms
`CONTRIBUTING.md`, "Documentation heading convention" sets, with or without
backticks:

```text
`PATH.md`, "Section Name"
"Section Name" in `PATH.md`
```

(The examples are fenced deliberately: the lint checks these forms wherever
they appear outside fenced code.) A backticked path followed by a
parenthetical, by `section` and a quoted name, or by a bare quoted name is
resolved too, and then fails with the form to write instead; `CHANGELOG.md`
keeps its shipped citations and is exempt from that check (#583). The anchor
lint above covers the `[text](file.md#anchor)` form, which is also how to cite
a heading that itself contains double quotes. Every quoted name is resolved,
not just the first — one citation can carry two. Paths resolve against the
repository root, then against the citing file's own directory, because both are
in use.

### Layout lint

`tests/lint/run-agents-layout.sh` — `AGENTS.md`, "Layout" lists the paths of
`manifest.txt`'s two groups, "The Work" and "Distributed with the Work", in the
same groups and order (#584). Descriptions are not compared, and the
"Repository only" group has no counterpart. An entry is recognized by its
shape, a path followed by two or more spaces and a description, so the prose
that opens a group is not read as one. Six fixtures pin the verdicts against
one shared fixture manifest.

### Section-sign lint

`tests/lint/run-section-sign.sh` — no tracked file contains U+00A7 SECTION
SIGN. A cross-reference names its heading instead, per `CONTRIBUTING.md`,
"Documentation heading convention". The ban
is over the character rather than over a spelling of it, so the check needs no
exception list — including for its own source, which builds the pattern from
bytes rather than writing the character. Control 1 plants an occurrence in a
scratch file and asserts the same search still finds it, so a clean run is
distinguishable from a search that stopped working.

### TeX Live digest lint

`tests/lint/run-texlive-digest.sh` — every `texlive/texlive@sha256:` reference
in the workflow files under `.github/workflows` names the same digest, and
there is at least one (#736). A bump that missed a copy would leave two TeX Live
releases testing one commit; the copies are one per TeX job, across two files.
It reads the files `git ls-files --cached --others --exclude-standard` lists,
so an unstaged workflow is checked too. Four controls run the same function
over `tests/lint/fixtures/digestfixture-*.yml`: two files that agree must pass;
two digests in one file, and one digest in each of two files, must fail; a file
with no digest must fail, so a search that stopped matching cannot report
agreement.

### Testphase key lint

`tests/lint/run-testphase-keys.sh` — no Work file but
`careerdossier-components.sty` names one of the six vertical-space keys
`latex-lab-testphase-block.sty` declares for its block templates, in code or in
a comment (#478). `ARCHITECTURE.md`, "Testphase interfaces stay behind one
wrapper", gives the rule and why the stable tagpdf API is exempt. The Work
files are read from `manifest.txt`. Four controls run the same search: over the
owner with its exemption lifted, which must hit, and over three fixtures
(`tests/lint/fixtures/testphasefixture-*.cls`): a key in code and a key in a
comment, which must hit, and a class calling only the tagpdf API, which must
not.

### Module-graph lint

`tests/lint/run-module-graph.sh` — the Work's module edges match the
declarations in each file's header (#731). Every Work file names, before its
`\Provides…` line, the private names of its module that other Work files use
(`%% Offers:`) and the internals of other packages or the kernel it reads
(`%% Reads:`), with `none` for an empty list. The lint has three rules: a
call to another module's private name that its owner does not offer, an
outside internal (a name with `@`) read where it is not declared, and a
`\RequirePackage` edge against the direction `ARCHITECTURE.md`, "Module
graph and data flow", sets, which includes any Work file loading `biblatex` or
`careerdossier-biblatex.sty`. It also fails a declaration that no longer
matches the code: an offer that is not defined or that no other file uses, and
a read the file does not make. The scan is lexical and ignores comments. One
control per verdict runs the same scan over a miniature Work under
`tests/lint/fixtures/modulegraph/`; its `README.md` lists the trees.

### Manual-name lint

`tests/lint/run-manual-names.sh` — every public name the Work declares is
documented in the manual, and every name the manual documents exists. Private
`\__cdossier_` names must not appear. It allows no exception: the declared
backlog of undocumented names it began with emptied in #243, and was deleted.
A name a release removed may appear only in the manual's section "Upgrading
from an earlier release", and only when `tests/lint/manual-retired-names.txt`
declares it with that release.

### Token-value lint

`tests/lint/run-token-values.sh` — the calibrated values the manual states,
in its `fontsize` table and under "Calibrated values", match what the source
declares. A stale number typesets and reads as authoritative. It also holds the
token table under "Spacing tokens: reporting a value is not rendering a gap" to
the set of spacing tokens the source allocates.

### CTAN packaging lint

`make ctan-lint` — `tests/lint/run-ctan-config.sh` loads `build.lua` under
`texlua` and checks its packaging configuration against
`tests/lint/ctan-config.lua`.
A Work file no `sourcefiles` glob matches, or a list naming something gone,
costs the archive a file and costs `l3build ctan` no error. It also reads the
archive's README, `README-CTAN.md`: the file states the version `build.lua`
derives, a license statement, and the tracker address, is at most 120 lines,
and has a name l3build renames to `README.md` (#867). It is its own
`CHECK_TARGETS` member rather than a `lint` script because it needs `texlua`.

### CTAN archive lint

`tests/lint/run-ctan-archive.sh` — reads the archive `make ctan` built,
`careerdossier-ctan.zip`, and checks its files against CTAN's upload addendum:
one top-level directory named for the package, exactly one README at its top,
no two files with the same content, no empty file or directory, no
operating-system or version-control file, no name outside
`A-Z a-z 0-9 . _ + -` or beginning with a dot, no two paths that differ only in
case, and no executable file. `make ctan` runs it after l3build; a missing
archive fails it. With `--self-test`, which is what `make lint` runs, it needs
no archive: it judges one clean listing and one broken listing per rule
(#868).

### Text-guard lint

`tests/lint/run-text-guards.sh` — the extracted-text guards in
`tests/lib/text.sh` answer three states, not two, so an unperformable check
reports as unperformable rather than as absent text.

### Runner-helper lint

`tests/lint/run-runner-helpers.sh` — drives the helpers in `tests/lib/runner.sh`
with stub `lualatex` and `latexmk` commands, so it needs no TeX. A compile whose
first pass fails reports that pass; every latexmk build passes `-g`; a missing
or empty log is "could not scan", not a clean log; normalization drops the
form-feed byte and keeps its line; and a missing or empty baseline is "could not
compare", not a match. A runner's own compile, scan, or comparison goes through
these helpers, apart from the builds whose flags differ on purpose, which
`tests/lib/runner.sh` lists (#781).

The same script drives the two helpers in `tests/lib/work.sh`. A manifest's
`.sty` or `.cls` outside "The Work" is not listed, and a missing or empty
manifest is refused; `\\%` starts a comment and `\%` does not.

### Baseline-regeneration lint

`tests/lint/run-update-baselines.sh` — runs `tests/update-baselines.sh` in a
fake tree, over stub runners and a stub `uname`, so it needs no TeX. An empty
pattern regenerates nothing; a pattern that selects nothing fails; off macOS,
without `mutool` or without `l3build`, every selected baseline that platform
cannot write is named with its reason; with every tool nothing is named; and a
runner that fails fails the run.

### Assertion-table lint

`tests/lint/run-assertion-tables.sh` — drives `tests/lib/assertions.sh` over a
throwaway table, so it needs no TeX. A table that names a fixture not on disk,
uses a key the runner does not know, lists a fixture with no key, or is missing
or empty is refused, with the entry's line; lookups return a fixture's values
whole and in table order. Then it loads each suite's real `assertions.txt` with
the keys that suite's runner passes, so a renamed fixture fails here first.

### List-remnant lint

`tests/lint/run-list-remnant.sh` — drives `tests/layout/list-remnant.awk` over
synthetic page geometry: a lone single-line item counts as one line, a wrapped
one counts its continuation lines at an indent read from the item, and a page
whose geometry could not be read gets no verdict.

### Smoke verdict lint

`tests/lint/run-smoke-verdicts.sh` — plants entries the smoke runner cannot
read (`Pass`, `pass needle`, an unknown verdict, and no verdict) in a copy of
`tests/smoke/run.sh` and runs each one alone. Each must fail the run with
`UNKNOWN VERDICT` and quote its entry. The runner checks the verdict before the
fixture file and before any compile, so the lint needs no TeX (#695).

### Commit-message hook lint

`tests/lint/run-commit-msg-hook.sh` — runs `.githooks/commit-msg` over the
fixture messages `tests/lint/fixtures/README.md` lists: those with a correct
trailer block, or none, are accepted, and those with a wrong role, key, or
block, or an AI `Co-authored-by:` line, are rejected with the message each one
expects (#855). A missing fixture, or an exit status other than 0 or 1, fails
the lint rather than counting as a rejection.

### Docs-only classifier lint

`tests/lint/run-docs-only.sh` — drives `tests/lib/docs-only.sh`, the one copy of
the docs-only path list, over the `docsonlyfixture-*` path lists and over a
throwaway repository built under `build/`. A list that is docs-only but for one
`.sty`, `doc/careerdossier.tex`, `Makefile`, `build.yml`, a rename into
`.agents/`, the classifier itself, or `README-CTAN.md` or `CHANGELOG.md`, which
the release archive ships, is not docs-only, and nor is an empty change; a
committed, staged, unstaged, or untracked change each counts; no `origin/main`
and no git checkout are unclassified. An exit status other than 0, 1, or 2 fails
the lint.

### Shell-harness lint

`tests/lint/run-shellcheck.sh` — shellcheck at `-S warning` over every runner
and helper in `tests/`, and over `.githooks/commit-msg`, which it names because
the hook has no `.sh` suffix. CI runs it with a pinned shellcheck
(`CONTRIBUTING.md`, "Pinned dependencies"); locally it runs the one installed.

### Runner-listing lint

`tests/lint/run-runner-listing.sh` — every `tests/lint/run-*.sh` on disk is run
by some target that `make check` runs: its path is a whole word of what
`make -n check-serial` prints (#781). A runner named only in a comment, or only
in a target outside `CHECK_TARGETS`, counts as not run. It reads the runners
from the directory rather than from git, so a new runner fails before its first
commit. Four controls run the same check: a planted runner beside copies of the
listed ones must be reported; so must a listed runner whose path is deleted
from the dry run, and one named only as the prefix of a longer word; and an
empty runner directory must count zero runners, which the assertion treats as a
failure.

## Visual review targets

Evidence for a human, not gates. Every target writes under the gitignored
`build/`; record the result in the pull request and never commit the artifacts.
None carries a baseline or belongs to `make check`.

| Target | Renders | Output |
| --- | --- | --- |
| `make review-page-two` | page two of five families, long-name variants, and every statement type | `build/page-two-review/` |
| `make review-matrix` | `{normal,narrow}` × `{10,11,12pt}` across four classes, 24 PDFs | `build/size-margin-matrix/` |
| `make review-entrymeta-muted` | `{column,inline,leader}` × `{italic,gray,both,plain}`, 24 PDFs | `build/entrymeta-muted-matrix/` |
| `make review-link-decoration` | the print/screen link-decoration pair | `build/link-decoration-review/` |
| `make review-linebreak` | a line-breaking parameter swept over both corpora | `build/linebreak-sweep/` |
| `make review-linebreak-parallel` | the same sweep, with one process per value | `build/linebreak-sweep/` |
| `make review-pagefill` | page fill and the atom forcing each break | `build/pagefill-review/` |
| `make review-spacing` | structural and visible gap at every boundary | `build/spacing/` |

Each renderer under `tests/layout/` — `render-page-two.sh`,
`render-size-margin-matrix.sh`, `render-entrymeta-muted-matrix.sh`,
`render-link-decoration.sh`, `report-pagefill.sh`, `sweep-linebreak.sh`, and
`sweep-linebreak-parallel.sh` — carries its own header comment describing what
to look at and how to read its output. `tests/spacing/` holds the spacing
report's probe and drivers.

The line-breaking sweep refuses a row it cannot trust instead of measuring it.
A build that exited non-zero, wrote no PDF or log, or, for a BibLaTeX document,
built no bibliography reads `BUILD-FAILED`. The value's summary line counts
such rows, and `sweep-record.txt` names them. Each sweep gives biber a cache of
its own, so concurrent sweeps cannot corrupt each other's Biber runs, and
`sweep-linebreak-parallel.sh` reports `done` only for a value with no refused
row. The two scripts' headers hold the rules (#627).

The page-fill floor is the one part of this that *is* asserted: `make layout`
enforces it, a fixture below it declares `% PAGEFILLFLOOR: <pct>` at the
fixture, and a declaration that is no longer needed fails the run. It is a
ratchet against the accepted corpus, not a fill policy.
