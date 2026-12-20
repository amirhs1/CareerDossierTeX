# Contributing to CareerDossierTeX

Thank you for helping improve CareerDossierTeX.

For people changing the code: how to propose, build, test, and submit a change.
"Names" below owns the naming rules, and [`AGENTS.md`](AGENTS.md) is the
equivalent contract for AI coding agents.

This project uses focused issues, short-lived branches, pull requests, repeatable LuaLaTeX builds, and incremental releases. The goal is not process for its own sake; the goal is a repository whose behavior and history remain understandable.

## Before contributing

Read:

- [`README.md`](README.md) for current support;
- the PDF manual, [`doc/careerdossier.tex`](doc/careerdossier.tex), for the
  public interface — build it with `make manual`;
- [`ARCHITECTURE.md`](ARCHITECTURE.md) for module boundaries;
- the [milestones](https://github.com/amirhs1/CareerDossierTeX/milestones) for
  release scope;
- the manual's section "Upgrading from an earlier release" before renaming
  public features;
- [`tests/README.md`](tests/README.md) before writing or running a test;
- [`LICENSE`](LICENSE) for the project license.

Do not implement a planned feature as though it is already part of the current release. Confirm that it belongs to the active milestone.

Large, unrequested, or unreviewed generated changes may be closed without a
line-by-line review. Open or claim a focused issue first for substantial work.

## AI-assisted contributions

AI coding assistants are welcome. The maintainer uses them, and the repository
publishes an [`AI-POLICY.md`](AI-POLICY.md) and agent contract (`AGENTS.md`) for
that reason. An AI-assisted contribution is held to the same standard as any
other contribution. The rules most often missed:

Own what you submit. Before opening the pull request:

- Read and understand the change, and be prepared to explain it and respond to
  review feedback.
- Meet the same `tests/` obligation as any behavior change and actually run
  every check you claim passed.
- Say in the pull request which AI tools you used and for what.
- Write issues, pull request descriptions, and replies in your own words. If
  an AI agent writes them for you, you answer for every word, and its text
  ends with its `Assisted-by:` trailer, with `not recorded` for an unknown
  model.

Pull requests that don't follow the policy may be closed without review.

### Setup

- [ ] `.claude/settings.json` is committed with the attribution block.
- [ ] `git config core.hooksPath .githooks` has been run in this clone.
- [ ] `.gitmessage` is committed.
- [ ] `git config commit.template .gitmessage` has been run, for commits
      written in an editor.
- [ ] A test commit made by each tool in use ends with one trailer block that
      includes `Assisted-by:` and no AI `Co-authored-by:`
      (`git log -1 --format=%B`).
- [ ] `.gitignore` ignores the agent files kept local: `CLAUDE.local.md`,
      `AGENTS.local.md`, `.claude/settings.local.json`, `.claude/worktrees/`,
      and `.claude/.cc-writes/`.

The `commit-msg` hook does not run for `git commit --no-verify`, for commits
made in the GitHub web interface, or for the merge commits GitHub creates, and
it passes any message that starts with `Merge` or `Revert`. CI's `trailers` job
runs it over every commit a pull request adds, wherever it was made, and
fails any of them, other than a merge commit, that has no `Assisted-by:`
trailer. A commit made without any AI tool ends with `Assisted-by: none`, the
whole value, so it passes both (`AI-POLICY.md`, "Disclosure").

## Development requirements

Development requires:

- Git;
- LuaLaTeX (LuaHBTeX);
- `latexmk`;
- a sufficiently complete TeX Live or MiKTeX installation;
- `pdftotext` from Poppler when running extraction, layout, or bibliography
  checks;
- macOS with `osascript` to run the extraction suite's Apple PDFKit check; it is
  skipped elsewhere, so run the suite on macOS at least once before release; and
- BibLaTeX and Biber when running the optional bibliography example or the full
  `make check` suite.

The ordinary resume, letter, and no-BibLaTeX CV paths do not require BibLaTeX
or Biber. Install LuaLaTeX: `AGENTS.md`, "Conventions a linter cannot express",
states the engine scope and what the unsupported engines do, and is not repeated
here.

## Work item structure

Three rules govern how work is divided across issues, pull requests, and
branches. They exist so the history explains itself: every change should be
traceable to a release, to a written rationale, and to a reviewable diff.

These three rules are documentation, not enforcement. What actually gates a
merge to `main` is the `Protect Main` ruleset; see "What actually gates a merge"
under "CI expectations".

Attractive but nonessential features belong in the backlog until the current
milestone is complete. Filing one is welcome; scheduling it into the active
milestone is a separate decision.

### 1. Every issue carries a milestone

The milestone answers *which release*, and almost every issue can answer it. An
issue without one is invisible to release planning and to the Project's `Phase`
field, which follows the milestone.

The exception is work whose release is **genuinely undecided** — deferred design
work with no scheduled release, or a proposal whose home has not been chosen.
Such an issue stays unmilestoned rather than take a milestone that would
misstate the plan, and it stays invisible to release planning on purpose until
that decision is made. Do not invent a placeholder milestone for it, and do not
park it in the furthest-out open milestone.
`gh issue list --state open --search "no:milestone"` lists the issues that
currently qualify; each records why its release is undecided, and an
unmilestoned issue without that reason is an oversight.

Every issue in a major or minor release's milestone is a sub-issue of that
release's epic. A bug found mid-milestone, a CI repair, or a documentation sync
takes the release epic and no other parent. Do not create a placeholder epic so
a lone issue has somewhere to sit. A patch release has no epic, so its issues
have no parent.

Where an epic exists, its **sub-issue graph is canonical**. A checklist in the
epic body is a rendering of that graph, not a second register — if the two
disagree, the graph is right. Prefer GitHub's rendered sub-issue progress over a
list maintained by hand.

### 2. Every pull request links an issue, with three exceptions

Use `Closes #...` or `Fixes #...` in the pull request body. The exceptions are:

- a revert of a merged change;
- a release chore, such as a version bump or a changelog assembly pull request;
- a CI, tooling, or lint repair that restores an existing check.

When an exception applies, the pull request body carries what the issue would
have: the problem, the proposal, and the acceptance criteria. The obligation is
that the reasoning exists in a reviewable place before the change merges — the
issue is the usual vehicle for it, not the only one.

An issue whose body would only restate its pull request's title is a sign that
an exception applies, not a form to fill in.

A pull request must not carry `Closes #...` or `Fixes #...` for an issue whose
acceptance criteria include an action the merge cannot perform: one that
`AGENTS.md`, "Git", reserves to the maintainer, or any other change outside the
pull request's diff. The link closes the issue the moment the pull request
merges, while that action is still undone, and prose beside the link in the
body does not stop it (#537). Two cases have happened:

- the `[release]` issue, which the tag completes, and the tag is pushed only
  after the release pull request merges;
- an issue completed by a change to the Project, as #477 was by its `Phase`
  option descriptions.

Read the issue's acceptance criteria before writing the link. If any criterion
begins "the maintainer has", write `Refs #...` instead, and give the pull
request body the problem, the proposal, and the acceptance criteria, as for an
exception. Close the issue by hand once the last such action is done.

### 3. Every pull request comes from a focused branch

Branch from an up-to-date `main`, for one issue, or for several issues only
when together they are one self-contained change. `AGENTS.md`, "Git", sets the
terms. Direct commits and pushes to `main` are reserved to the maintainer;
that section states the reservation and the rest of the maintainer-only action
set, which this guide does not repeat.

A branch has no deadline: it lives until it merges or is closed, and the
`Protect Main` ruleset already requires it to be up to date with `main` before
it merges. Each update reruns every required check, so bring a branch up to
date only when it is next to merge, or for one of the other reasons `AGENTS.md`,
"Git", names. Bring it up to date by merging `main` into it; once review has
begun, do not rebase it.

## Names

Two axes name every change. _Type_, the kind of change, is one word list, used
unchanged as the branch prefix, the commit type, the pull request title's
type, and the label `type:<word>`. _Area_, the part of the repository, is one
list, used unchanged as the commit scope, the issue title's bracket, and the
label `area:<word>`. Scope and area are one list.

```text
types: feat fix docs test refactor ci chore release
areas: core tokens typography theme components bibliography resume letter cv statement i18n build documentation agents
```

| Area                                  | Covers                                                                                         |
| ------------------------------------- | ---------------------------------------------------------------------------------------------- |
| `core`                                | `careerdossier-base.sty`: profile metadata, keys, validation                                   |
| `tokens`                              | `careerdossier-tokens.sty`: type scale, vertical rhythm, lists, page geometry                  |
| `typography`                          | `careerdossier-typography.sty`: engine guard, fonts, semantic text roles                       |
| `theme`                               | `careerdossier-theme.sty`: colour, rule, and link tokens                                       |
| `components`                          | `careerdossier-components.sty`, `careerdossier-links.sty`, and `careerdossier-metadata.sty`: shared document parts, links, PDF metadata |
| `bibliography`                        | `careerdossier-biblatex.sty` and the BibLaTeX and Biber path                                   |
| `resume`, `letter`, `cv`, `statement` | each class, its layout, and its examples                                                       |
| `i18n`                                | document language and translated strings                                                       |
| `build`                               | `Makefile`, `build.lua`, the test harness and lints, `.github/workflows/`                      |
| `documentation`                       | `README.md`, `CHANGELOG.md`, `CONTRIBUTING.md`, `doc/`, the issue and pull request templates   |
| `agents`                              | `AGENTS.md`, `CLAUDE.md`, `AI-POLICY.md`, `.agents/`, `.claude/`, `.githooks/`, `.gitmessage`  |

A test for one module takes that module's area.

| Name                          | Form                                        |
| ----------------------------- | ------------------------------------------- |
| Branch                        | `<type>/<short-name>`, with no issue number |
| Commit and pull request title | `<type>(<area>): <imperative summary>`      |
| Issue title                   | `[<area>] <imperative summary>`             |
| Epic                          | A parent issue, titled as an issue          |
| Milestone                     | `v<MAJOR>.<MINOR>.<PATCH>`, the release     |
| Tag and release title         | `v<MAJOR>.<MINOR>.<PATCH>`                  |

A short name is a few lowercase words joined by hyphens. Pick the type for the
main purpose of the work.

Labels combine: one `type:` plus one or more `area:`. There are no
combination labels. Status and priority are not labels. Three labels
sit outside the two axes: `breaking-change`, `technical-debt`, and
`help-wanted`.

Issue templates set a default type: `type:fix` for a bug report, `type:feat`
for a feature request; the development and epic templates set none.

### Where these names are used

- `.gitmessage`
- `.github/pull_request_template.md`
- `.github/ISSUE_TEMPLATE/*`
- `.agents/skills/create-branch/SKILL.md`,
  `.agents/skills/draft-release/SKILL.md`,
  `.agents/skills/open-issue/SKILL.md`,
  `.agents/skills/open-pull-request/SKILL.md`,
  `.agents/skills/write-commit/SKILL.md`
- `.agents/skills/project-metadata/SKILL.md`,
  `.agents/skills/project-metadata/reference.md`
- `AGENTS.md`, "Git"

Each of these cites this section.

### Citing an issue in a comment

A comment cites an issue or pull request only where "Comments" allows it: when
a reader must open the issue to change the code safely. Where it does, it cites
in one form, `(#N)`, after the words it supports: `the gap below the stack is
one token per family (#223).` Several numbers share one pair of brackets,
`(#294, #308)`. Where the number is the subject or object of the sentence it
stands bare, as in `#204 fixed the mechanism` or `the half #428 left out of
scope`.

Write neither `issue #N` nor `(see issue #N)`, and do not open a comment with an
`Issue #N:` label. One form carries no claim about whether a reader should open
the issue. A comment that needs the reader to open it says why in its own words.

Two kinds of text are outside this rule. A Markdown file may cite through a
link, `[issue #96](…)`. Text a script prints at run time keeps its wording,
because that wording is its output.

## Issue workflow

Open or select an issue before starting a meaningful change, subject to the
exceptions in "Every pull request links an issue" above.

An issue has two halves. A form in `.github/ISSUE_TEMPLATE/` fills the body;
it cannot set the Project fields, which are required too. `AGENTS.md`,
"Settled decisions", records that division: the form supplies the body, and
the `open-issue` skill the procedure around it, fields included.

A good implementation issue explains:

1. the problem or deliverable;
2. what is included;
3. what is excluded;
4. likely affected files, as the output of a search rather than of recall, with
   the command that produced the list recorded beside it. An issue scoped to the
   first file someone noticed the statement in is fixed in that file alone;
5. observable acceptance criteria; where the issue concerns a statement or value
   that could appear in more than one place, at least one of them is a command
   over the repository rather than a check of the files named in item 4, scoped
   by **excluding directories, never by filtering in on extension**.
   `--include='*.md'` matches no file that has no extension, so it is blind to
   `Makefile` and `LICENSE`, and to whatever extensionless file is added next;
   `git grep` needs neither flag, since it searches only tracked files and so
   never `build/`. A criterion narrower than the defect is worse than none: it
   certifies the fix that left a copy behind. #275 and #491 are the cases that
   established this rule;
6. the test files under `tests/` that will prove those criteria;
7. where the issue prescribes a *mechanism* rather than an outcome, the smallest
   command that would show that mechanism does not work, and the result of
   running it — see "How this could be wrong" in the templates;
8. the release milestone, which is required, and the parent epic when the issue
   is part of one.

Use focused issues that can be completed on one branch. Split work that becomes too broad.

The templates in `.github/ISSUE_TEMPLATE/` encode that structure. Pick by what
the issue delivers, not by which one you filed last:

| Template | For |
|---|---|
| `development.md` | documentation, tests, refactoring, CI, or agent tooling |
| `feature_request.md` | a user-visible or maintainer-visible new capability |
| `bug_report.md` | a reproducible LaTeX, layout, or build defect |
| `epic.md` | work that genuinely decomposes into several issues |

`development.md` is the ordinary case here — most issues in this repository are
`type:docs` or `type:test` — and it is the only one that pre-applies no `type:*`
label, because the kind varies across the work it covers. File from one of the
four rather than a blank body; blank issues are disabled. From the command line:
`gh issue create --template development.md`.

### Bug reports

Include:

- what happened;
- what you expected;
- a minimal `.tex` reproducer;
- the exact compile command;
- the smallest useful log excerpt;
- operating system;
- TeX distribution and version;
- LuaLaTeX (LuaHBTeX) version;
- CareerDossierTeX version or commit;
- whether the behavior worked in an earlier release.

### Feature proposals

Describe:

- the user-visible result;
- motivation;
- included and excluded scope;
- proposed public interface;
- likely files;
- acceptance criteria;
- testing approach;
- intended milestone.

Public API proposals should include example LaTeX syntax before implementation begins.

### Project Status convention

The Project `Status` field holds workflow state. Its options, in the Project's
own order:

| Status      | Meaning                                            |
| ----------- | -------------------------------------------------- |
| Backlog     | Accepted but not ready or not currently scheduled  |
| Ready       | Defined enough to start                            |
| In Progress | Active branch or implementation exists             |
| Done        | Merged, closed, or otherwise completed             |
| In review   | Pull request is open and awaiting checks or review |

Option lookup is by name, so copy an option's exact string from the Project,
never from this table; `.agents/skills/project-metadata/reference.md`,
"Read option strings live, never from prose", says how.

- A parent epic can be `In Progress` while its release is active; its
  sub-issues move through the workflow individually.
- A newly opened draft pull request is `In Progress`: it is still active work,
  not yet a review request. It becomes `In review` only once the maintainer
  marks it ready, so draft status decides where both meanings read as true.
  This is the only statement of the rule; the skills defer here.
- Merged pull requests and closed issues become `Done`.

### Phase numbering convention

Phases group releases into stages of the product plan. The Project `Phase`
field is canonical; its options carry a number and a short label, such as
`Phase 2 — Academic`. The table below is the cross-walk from each release to
its phase, and only the numbers must agree with the options.

- Every shipped major or minor release has its own phase: `vX.0.0` and `v0.Y.0`
  each get one `Phase` option and one row in the table.
- A patch release has no phase of its own. Its issues carry the phase of the
  minor release they correct, and it gets a row in the table under that phase.
- A release that never ships has no phase number, and is referred to by name:
  `v0.3.0` gave up `Phase 3` when it was dropped, and `v1.1.0` closed empty
  without one.
- A phase may exist with no milestone, as `Phase 0 — Inventory` does. Do not
  create a milestone to give an existing phase a release.
- To add, drop, or reorder a phase, change the Project field first, then the
  table. When a release ships, is dropped, or closes empty, its row's status
  changes in the same pull request.
- A `Phase` option's description is identity only, in the shape
  `<what the phase is>. <release(s)>. CONTRIBUTING.md "Phase numbering convention" is canonical.`
  The option lives outside the repository, where no pull request or lint
  reaches it, so a release's goal stays in the table and its scope in its
  milestone and epic (#477).
- After a renumbering, check `git grep -nE "Phase [0-9]"`: references to
  `Phase 0`, `Phase 1`, and `Phase 2` are stable, but any higher number outside
  this table needs review.

| Version | Release goal | Status | Phase | Project `Phase` option |
| --- | --- | --- | --- | --- |
| — | Pre-release inventory and baseline | Complete | 0 | `Phase 0 — Inventory` |
| `v0.1.0` | English industry resume and cover letter | Released | 1 | `Phase 1 — Industry` |
| `v0.1.1` | English industry dossier plus metadata and build corrections | Released | 1 | `Phase 1 — Industry` |
| `v0.2.0` | Academic CV, academic letter, and bibliography support | Released | 2 | `Phase 2 — Academic` |
| `v0.2.1` | PDFKit text-extraction correction | Released | 2 | `Phase 2 — Academic` |
| `v0.3.0` | Farsi, bilingual, and right-to-left support | **Dropped — 2026-07-16** | — | _(none — slot reused)_ |
| `v0.4.0` | LuaLaTeX transition and opt-in tagged-PDF preview | Released | 3 | `Phase 3 — Engine and Accessibility` |
| `v0.5.0` | Statement classes and broader customization | Released | 4 | `Phase 4 — Expansion` |
| `v0.6.0` | Calibrated type scale, vertical rhythm, and page geometry | Released | 5 | `Phase 5 — Calibration` |
| `v0.7.0` | Page furniture placement, the `medium` output-context option, and spacing ownership | Released | 6 | `Phase 6 — Spacing Ownership and Output Medium` |
| `v0.8.0` | Semantic structure, tagged-output metadata, and the public typography and colour roles | Released | 7 | `Phase 7 — Semantic Structure and Tagged Output` |
| `v0.9.0` | Documentation set, revised examples, PDF manual, and CTAN archive | Released | 8 | `Phase 8 — Documentation, Examples, and Release Readiness` |
| `v0.10.0` | Duplication removed, defects fixed, and each rule given one home | Released | 9 | `Phase 9 — Consolidation and Correctness` |
| `v0.11.0` | Breaking and additive interface changes, released before the freeze | Released | 10 | `Phase 10 — Interface Changes` |
| `v0.12.0` | The fixes and renames that the 2026-11-07 review found, released before the freeze | Released | 11 | `Phase 11 — Pre-freeze Corrections` |
| `v1.0.0` | Stable, documented public API — the freeze, after every file is reviewed | Planned | 12 | `Phase 12 — Stable API` |
| `v1.1.0` | Themes and font families | **Closed empty — 2026-08-05** | — | _(none — never had an option)_ |

## Standard branch workflow

Update `main`:

```bash
git switch main
git pull --ff-only
```

Create a branch:

```bash
git switch -c feat/resume-class
```

Inspect changes regularly:

```bash
git status
git diff
```

Stage files intentionally:

```bash
git add careerdossier-resume.cls
git add examples/industry/resume-english.tex
```

Commit and push:

```bash
git commit -m "feat(resume): add initial English resume class"
git push -u origin feat/resume-class
```

A person may open a draft pull request early, when the work is incomplete but
ready for CI or design discussion. An agent pushes only a close-out-complete
branch, as `AGENTS.md`, "Git", says.

Keep the branch focused, on the terms "Every pull request comes from a focused
branch" sets out above.

## Commit messages

Use a lightweight Conventional Commits format:

```text
type(scope): imperative summary
```

"Names" above sets the types and scopes.

Each commit should represent one coherent change. Avoid combining unrelated API, typography, CI, and documentation edits in one commit.

## Local builds

Build every supported example:

```bash
make
```

Clean generated files afterwards:

```bash
make clean
```

`tests/README.md`, "Running the harness", says how to run every suite with
`make check`, scope one while you iterate, and run its fixtures concurrently.

`make help` is the authoritative target list, and the `Makefile`'s
`CHECK_TARGETS` variable — which both `check` and `check-serial` dispatch — is
the authoritative suite list. Prefer both to any prose enumeration, here or
elsewhere. A hand-maintained copy of either will drift, and a drifted copy is
how the `annotations` suite came to be omitted from a run that was then reported
clean.

A local check and the matching CI job are equivalent, but not textually
identical. Most jobs run the same `make` target you would; `extraction`,
`tagging`, `smoke`, and `layout` invoke `tests/<suite>/run.sh` directly and
`regression` runs a bare `l3build check` — in each case the same command the
target itself wraps, with no selector (`tests/README.md`, "Scoping a suite while
you iterate"). `smoke`,
`layout`, and `tagging` also pass `--jobs "$(nproc)"`, which the targets pass
only when you set `JOBS`. If you change a command in one place, change it in
the other.

Target and job names overlap but are not in bijection, so do not derive one from
the other. The extraction and bibliography *targets* are `extract-test` and
`bibliography-test`, while the matching *jobs* are `extraction` and
`bibliography`; job `cv` runs `make academic-cv academic-bibliography` and job
`statement` runs `make statements`; and `examples`, `example-test`, `check`,
`check-serial`, `check-parallel`, `test`, `clean`, `ctan`, and every `review-*`
target have no job at all. Two of those need a word. `ctan-lint` is dispatched by `make check`
like any other suite, but its CI cover is a *step* of the `regression` job
rather than a job of its own: it loads `build.lua` under `texlua`, so it cannot
run in the TeX-free `lint` job, and the `regression` job already loads that file.
And `ctan` builds the release archive — a release-time action rather than a
per-pull-request one, which is why `ctan-lint` checks the configuration on every
run while the target itself is called for by `MAINTAINING.md`, "Building the
archive".

The underlying invocation, if you prefer to run it directly or need to build a
single document:

```bash
latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/industry/resume-english.tex

latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/industry/letter-industry.tex
```

Do not state that a build passes unless you have run it or CI has run it successfully.

## Testing

The obligation is one sentence: a behavior change is incomplete until the
smallest test that fails without it is committed alongside it. Everything else —
where test material lives, which kind of test a given concern takes, the
coverage a change has to satisfy, each suite and review target in turn, how a
baseline is regenerated, and what to read in the logs and the rendered pages
afterwards — is stated in [`tests/README.md`](tests/README.md), which is
canonical for all of it and is not summarized here. Read the section that covers
what you are changing; it is reference material, not a document to read through.

How to run the suites is there too, under "Running the harness"; "Local builds"
above says how a target relates to its CI job, and "What actually gates a
merge" says what CI requires.

## Coding conventions

### Public names

Use the `CDossier` prefix for public commands and environments:

```latex
\CDossierSetup
\CDossierSection
\begin{CDossierEntry}
```

Use explicit names that describe document behavior.

### Internal names

Prefer private `expl3` names:

```latex
\__cdossier_<module>_<action>:<signature>
```

Do not use private commands in examples or documentation.

### Package responsibility

Place code according to ownership. `ARCHITECTURE.md`, "File
responsibilities", carries the concern-to-module map and the per-file detail,
and `AGENTS.md`, "Layout", the dependency direction and the two
standing rules about page geometry and the CV's independence from BibLaTeX.
Neither is reproduced here.

One rule this guide adds: do not duplicate contact-line logic inside the
classes.

### Maintainable LaTeX

Prefer:

- LaTeX3 key-value interfaces for structured options;
- `xparse` or modern kernel command definitions;
- semantic commands;
- grouped local formatting;
- explicit errors and warnings;
- comments as "Comments", below, sets them.

Avoid:

- unnecessary TeX primitives;
- undocumented global assignments;
- duplicated language-specific classes;
- silent acceptance of unsupported options;
- clever expansion tricks when a readable solution exists.

### Comments

Comments state what the code beside them must keep true and why the code alone
does not show it: a constraint, an invariant, an interface. They do not tell
how the code came to be. What was tried, what an earlier version did, and which
issue asked for the change go in the commit message. A comment cites an issue
only when a reader must open it to change the code safely. A rationale longer
than about ten lines goes in `ARCHITECTURE.md`, and the comment points to it by
section name.

This holds for every file with comments: the packages and classes, the tests,
`build.lua`, the `Makefile`, the scripts, and the workflows.

### Optional fields

`AGENTS.md`, "Conventions a linter cannot express", states how optional fields
are rendered and is not repeated here. The implementation consequence: do not
generate every separator first and attempt to remove the empty ones later.

### Engine support

`AGENTS.md`, "Conventions a linter cannot express", states the engine scope,
and `AGENTS.md`, "Settled decisions", rules out partial XeLaTeX or pdfLaTeX
support; neither is repeated here. One thing specific to writing the code:
`careerdossier-typography` owns the guard.

## Documentation requirements

Update documentation in the same pull request as the related behavior.

A reference document, such as `ARCHITECTURE.md`, states the rule, the
constraint that makes it non-obvious, and the issue that decided it; the alternatives considered and the
measurements that discriminated between them belong in that issue. The test is
which sentences a person about to re-propose the change would need to read in
order to stop — those stay, and the rest is evidence for them. Check with
`gh issue view <n> --comments` and write the derivation into the issue before
cutting it from the document, because several issues do not carry their own
(#479).

### Documentation heading convention

Number a heading only where a tool generates the number. The PDF manual,
`doc/careerdossier.tex`, is numbered: LaTeX numbers its sections and resolves
every `\ref`, so inserting a section renumbers each citation of it in the same
build. Markdown headings carry no section number. There a number is typed by
hand in the heading and again in every citation, and GitHub bakes it into the
anchor, so inserting one heading silently breaks every link below it (#447).

A Markdown cross-reference names the heading in the form the shared agent
templates use: the path, a comma, and the heading in double quotes. The same
form cites a heading at any depth.

```text
Correct:   `ARCHITECTURE.md`, "Dates and right alignment"
Incorrect: `ARCHITECTURE.md` <U+00A7>3.4
Incorrect: `ARCHITECTURE.md` <U+00A7> "Dates and right alignment"
```

`<U+00A7>` stands for the section sign, which no tracked file contains (see
"The section sign is banned outright" below).

A generator would reopen the question: if Sphinx, mdBook, or Bikeshed ever
builds the Markdown files, the generator owns the number and numbering becomes defensible.
Three things sit outside the rule: `CHANGELOG.md`, whose headings are versions
and whose shipped entries stay as written, with only their links repointed when
a heading moves (#259, #263); Phase numbers, which are a Project field; and a
heading's release stamp, which belongs in the body under the heading.

`tests/lint/run-markdown-anchors.sh` fails when a `](TARGET.md#anchor)` names a
heading that no longer exists, and `tests/lint/run-prose-pointers.sh` when a
citation names a file or heading that does not exist, or takes any other form
than the one above.

### The section sign is banned outright

U+00A7 SECTION SIGN appears in no tracked file, commit message, issue body, or
pull request body: not before a number, not before a quoted heading, and not as
a noun. `tests/lint/run-section-sign.sh`, which `make lint` runs, fails naming
every file and line that carries it. The ban covers the character, not a
spelling of it, because an exception list let four forms coexist until #520,
and a contributor copying the nearest example never reads the exception.

A citation of an external numbered document spells the word out, as in Common
Changelog's `section 2.4.1`. Git history, closed issues, and merged pull request
bodies stay as written; nothing in the repository can lint prose typed into
GitHub, so there the rule is the only mechanism.

### One ASCII spelling for a word that has one

An English word with an ordinary ASCII spelling is written that way in every
tracked file, even where a loanword accent is defensible: `resume` and
`Resume`, never with an acute accent on either `e` (#543).
`tests/lint/run-accented-spellings.sh`, which `make lint` runs, fails naming
every file and line that carries an accented spelling, precomposed or
decomposed.

The ban covers the word, not the accent. An accented character that carries
meaning is data and stays: the names under `tests/extraction/`, such as
`Montréal`, `Zoë`, and `Dvořák`, are the subject under test, and none contains
the letters the lint searches for, so it needs no exception list. Prose about
the document genre is unaffected, and Git history, closed issues, and merged
pull request bodies stay as written.

### Update the manual (`doc/careerdossier.tex`) when:

- a public command is added, changed, or removed;
- a class option or setup key changes;
- a default changes;
- validation behavior changes;
- a public warning or error changes meaningfully.

The manual is the interface reference, and its section "Compatibility" holds
the stability policy authors rely on (#263). Build it with `make manual`, and read the built PDF
rather than the source before deciding the wording reads correctly.
`make lint` fails if the manual documents a private LaTeX3 name, documents a
public name that appears in no file of the Work, or declares a release the Work
does not.

The manual marks the release that added each public name, with `\since` under
the heading of the section that documents it (the manual's section "Release
marks"). A change after `v1.0.0` that adds a public command, environment,
option, key, or token puts `\since{<version>}` where the manual documents the
new name, with the version of the change's milestone; one that changes the
behaviour of a marked name adds the optional argument,
`\since[<version>]{1.0.0}`, or gives the name its own mark when the rest of its
section is unchanged. No lint reads the marks.

### Update `ARCHITECTURE.md` when:

- module responsibilities change;
- dependency direction changes;
- a new shared package is introduced;
- language, testing, or build strategy changes;
- the reading order a document must extract in changes;
- a rule about the text layer, its Unicode mapping, or copy-paste integrity
  changes;
- what tagged structure is required to say, or what a validator result is taken
  to license, changes;
- a font or ligature policy that extraction depends on changes.

The last four belong to its section "Text extraction and tagging", which holds
the design rules for extraction, tagging, and fonts — what the output has to do
and why — and no fixture, baseline, procedure, or recorded result.

### Update `tests/README.md` when:

- a suite, review target, fixture group, or runner selector changes;
- a threshold, floor, or accepted exception changes;
- the coverage a kind of change owes changes;
- a baseline regeneration procedure changes;
- a fixture, baseline, or extractor in the extraction or tagging suites
  changes; or
- a manual procedure, such as the screen-reader or portal pass, changes.

### Update the release checklist when:

The checklist and the procedure around it are `MAINTAINING.md`, "Release
procedure" and "Release checklist". Update them when:

- a per-release gate is added, removed, or reworded;
- the CTAN packaging or licence-audit requirements change;
- a check's supporting evidence moves to a different suite or document.

### Update the manual's upgrade notes when:

- a public command or key is renamed;
- behavior changes incompatibly;
- users need a replacement example;
- rendered output changes with no name changing, by a fix or by a new default,
  which takes a line under "Status" rather than an entry.

The upgrade notes are the manual's section "Upgrading from an earlier release",
in `doc/careerdossier.tex`. An entry is a `\subsubsection` under its release's
`\subsection`, takes this shape, and belongs in the same pull request as the
change it describes:

```latex
\subsubsection{\cmd{OldCommand} renamed to \cmd{NewCommand}}

<What changes for a document: whether it needs a source edit, and whether it
reflows.>

\begin{latexcode}
% Before
\OldCommand{...}

% After
\NewCommand{...}
\end{latexcode}
```

The entry says what a document needs; why the change was made stays in the
issue and pull request `CHANGELOG.md` links. A name the change removes or makes
private also takes a line in `tests/lint/manual-retired-names.txt`, with the
release: the manual-name lint accepts a removed name only inside this section,
and only when that list declares it.

The stability policy adds two requirements to the shape above:

- A deprecation entry names the old name, the new name, the release that
  deprecated it, the release that removes it, and the edit a document needs.
- A recipe that restores earlier output quotes a literal value, never a token
  the same release moves. `v0.7.0`'s recipe for keeping the earlier header
  spacing first read `\CDossierProseParSkip`, which the same release halved, so
  it restored half the spacing it claimed to
  ([#185](https://github.com/amirhs1/CareerDossierTeX/issues/185), recorded in
  [#259](https://github.com/amirhs1/CareerDossierTeX/issues/259)); the
  recipe now writes the value out, `7.25pt` at `fontsize=12pt`.

A toolchain break is not an API rename and does not take that shape: the
`v0.4.0` XeLaTeX-to-LuaLaTeX change is written as an upgrade guide, the
manual's "`v0.4.0`: XeLaTeX to LuaLaTeX", instead. The stability policy both serve is the
manual's section "Compatibility".

### Update `CHANGELOG.md` when:

- a release is drafted, and at no other time.

A pull request adds no entry. The `draft-release` skill writes each release's
section in [Common Changelog](https://common-changelog.org) form from the
commits since the last tag. Until the next release, `[Unreleased]` keeps the
entries it has, and that release's section replaces it; earlier sections stay
as written.

A change earns a line by being *user-visible*: `manifest.txt` describes
`CHANGELOG.md` as "user-visible changes per release", and that is the whole test
— what changed, not who ran it. A change that alters rendered output, a public
name, or a documented behavior earns a line however internal its cause looks.
Maintainer tooling and agent instructions do not: `.agents/`, `.claude/`, a CI
workflow, a maintainer-only script, or a `Makefile` target a contributor is told
to run, which is documented here instead. The boundary is not applied backwards:
shipped entries it would not have produced stay as written (#260), and a scope
note under each affected release's own heading in `CHANGELOG.md` names them
(#410, #413).

## Proposing public API changes

Before implementing a significant public API change:

1. open or update an issue;
2. describe the problem;
3. show proposed syntax;
4. provide at least one usage example;
5. identify compatibility consequences;
6. explain why a local fix is insufficient;
7. assign the correct milestone.

A public API change should answer:

- Is the name clear?
- Is the default predictable?
- Can unsupported values be rejected?
- Does it belong to the correct module?
- Can it be tested with a minimal example?
- Does it create unnecessary future compatibility obligations?

The stability policy is the manual's section "Compatibility": it is the
promise authors read, and it owns what is public, which release may carry which
change, and the deprecation cycle. The rules below are the contributor's side
of it.

### Before and after `v1.0.0`

The policy governs the interface `v1.0.0` freezes, and only its deprecation
cycle waits for the freeze. What `v1.0.0` itself may still change at once is
what [#710](https://github.com/amirhs1/CareerDossierTeX/issues/710) audits
for.

### Renaming a private name

The manual's rule for what is public is the one
[#242](https://github.com/amirhs1/CareerDossierTeX/issues/242) settled: three
public-prefixed names that nobody had meant to publish were public all the
same, so making them private took an upgrade-notes entry, like any other
removal.

A private name owes users nothing, although the Work's own files call one
another's private names: the coupling is internal to the Work, not an
interface. A private rename is still not free of risk. Outside `\ExplSyntaxOn`
a private name never runs, with no error
([PR #250](https://github.com/amirhs1/CareerDossierTeX/pull/250)), so a call
site the rename missed fails silently. Regression coverage, not a deprecation
cycle, is what protects those call sites. Each Work file's header also declares
which of its private names other Work files use, and `make lint` fails a call
across modules that the owner does not declare (`tests/README.md`,
"Module-graph lint"), so a call site in another file that a rename missed fails
there too.

### Where the rules come from

Four changes before `v1.0.0` set the practice these rules describe. Each was
recorded in the upgrade notes, and none had a policy to follow.

- `v0.6.0` removed `density=compact|standard` from the resume and the CV, so
  passing it stops with an unknown-option error
  ([#141](https://github.com/amirhs1/CareerDossierTeX/issues/141),
  [#142](https://github.com/amirhs1/CareerDossierTeX/issues/142)), and changed
  every class's type sizes, spacing, and default size or margin, so every
  document reflowed. Its upgrade notes kept the two apart: a source edit only
  where a document passes `density`, a reflow in every document.
- `v0.7.0` renamed seventeen of the twenty-two vertical-spacing tokens onto one
  grammar, `\CDossier<Family><Scope><Position>Skip`
  ([#203](https://github.com/amirhs1/CareerDossierTeX/issues/203)), with a
  table from each old name to its new one and no value changed. The same
  release retuned seventeen ratios, recorded in an entry of its own with a
  table of old and new values.
- [PR #237](https://github.com/amirhs1/CareerDossierTeX/pull/237), in
  `v0.7.0`, retired `\CDossierSharedHeaderAboveSkip`, a token that could not
  change output at any value. Setting it became an undefined-control-sequence
  error, and its entry says to delete the setting.
- [#242](https://github.com/amirhs1/CareerDossierTeX/issues/242), in
  [PR #250](https://github.com/amirhs1/CareerDossierTeX/pull/250), made three
  public-prefixed names private, each with an upgrade-notes entry. PR #250
  found the `\ExplSyntaxOn` trap described above.

What the rules keep from them: an upgrade-notes entry for every change to a
public name, the edit shown before and after, and a notice of reflow kept apart
from the notice of a source edit. Where the rules depart: each of the four
removed the old name or option in the release that changed it, with no warning,
which the policy allowed before `v1.0.0`. After `v1.0.0` the same change
follows the manual's deprecation cycle, because from then on public commands,
keys, options, and documented behaviour are to be treated as stable. The
table's row for an error on input that was ignored before came from
[#690](https://github.com/amirhs1/CareerDossierTeX/issues/690), the first such
fix.

## Pull requests

A pull request should include:

- a concise summary;
- the problem, with evidence;
- linked issues, using `Closes #...` or `Fixes #...` for each issue the pull
  request completes and `Refs #...` for one whose acceptance criteria the merge
  cannot satisfy (see "2. Every pull request links an issue, with three
  exceptions" above), or, under one of the three exceptions there, the
  problem, proposal, and acceptance criteria stated in the body instead;
- a focused change list;
- public API impact;
- tests added or updated under `tests/`;
- testing performed, including the expected pre-fix failure when demonstrated;
- visual verification when layout changed;
- decisions, risks, and follow-up work.

Its title, in the form "Names" sets, describes the whole branch rather than any
one commit. Do not close an epic from an early implementation pull request;
close the focused sub-issue instead.

A person uses a draft pull request while implementation is incomplete; an
agent opens every pull request as a draft, from a close-out-complete branch.

### Self-review checklist

Before marking a pull request ready:

- read the full diff;
- remove unrelated files;
- verify public names;
- confirm comments follow "Comments";
- confirm generated build files are not committed accidentally;
- compile affected examples;
- inspect PDFs and logs;
- confirm new behavior has a focused committed test under `tests/`;
- test missing optional fields;
- update documentation;
- confirm CI passes;
- resolve review conversations.

## Merge strategy

Pull requests merge with a merge commit, the only merge method the repository
allows. The merge commit takes the pull request's title as its subject and the
pull request's description as its body, so write the title as a final commit
subject:

```text
feat(resume): add English industry resume class
```

Every commit on the branch lands on `main` unchanged, so keep each one
coherent.

After merging:

```bash
git switch main
git pull --ff-only
git branch -d feat/resume-class
```

Delete the remote branch when it is no longer needed.


## Licensing contributions

CareerDossierTeX is distributed under the LaTeX Project Public License, version 1.3c or, at your option, any later version.

By submitting a contribution, you agree that it may be distributed under the same license.

When adding or changing licensed source files:

- keep the official `LICENSE` text unchanged;
- add the project copyright, license, maintenance-status, and maintainer notice to new `.cls` and `.sty` files;
- update `manifest.txt` when the set of files constituting the LPPL Work changes;
- identify third-party code, fonts, images, or other assets and confirm that their licenses are compatible;
- do not copy code from another project without preserving its required notices.

The public class and package files should state that the Work has LPPL maintenance status `maintained` and that the current maintainer is the maintainer `manifest.txt` names.

## Generated files

Do not commit routine build output:

```text
*.aux
*.bbl
*.bcf
*.blg
*.fdb_latexmk
*.fls
*.log
*.out
*.run.xml
*.synctex.gz
*.toc
```

Project policy:

- `.tex`, `.cls`, `.sty`, `.bib`, and documentation files are authoritative;
- CI PDFs and logs are artifacts;
- selected PDFs may be attached to releases.

## CI expectations

The build workflow should:

- run on pull requests;
- run on pushes to `main`, every job whatever the commit touches;
- cancel a pull request's run still in progress when a newer commit on the same
  pull request starts one, and never cancel a run on a push to `main` (#633).
  The `concurrency:` comment in `build.yml` says how each half is guaranteed;
- on a docs-only pull request, one whose diff since the merge base touches only
  the paths `tests/lib/docs-only.sh` lists, skip every TeX job, which is every
  job in the TeX Live container, `toolchain` among them, and still run `lint`
  (#568, #614). The `changes` job in `build.yml` calls that script, and so
  does `make check`, so CI and the local run share one path list (#603);
- on a pull request, run `.githooks/commit-msg`, read from the base commit,
  over the message of every commit the pull request adds: the `trailers` job
  (#782). It also fails a commit with no `Assisted-by:` trailer, which the
  hook alone would pass; merge commits are exempt from both;
- run actionlint over every workflow file, including each `run:` block
  through shellcheck: the `actionlint` job (#782);
- run every committed automated suite under `tests/` that applies to the active
  milestone;
- compile every supported example: the `examples` matrix job, one entry per
  class, each reporting under its own check name (#782);
- fail when compilation fails;
- upload PDFs and logs as artifacts;
- record the tested toolchain beside the output it produced, and fail when the
  record is incomplete, so a result can be attributed to the build that
  produced it ("Pinned dependencies" says where the list lives);
- keep its commands locally reproducible where practical;
- pin every container and third-party action to an immutable reference.

One workflow is the exception, on purpose: `texlive-latest-scheduled.yml`
runs every TeX suite in `CHECK_TARGETS` on the unpinned
`texlive/texlive:latest` each week, and by hand, so upstream TeX Live drift
shows up before a digest bump (#782). It runs on no pull request or push, so
it is never a required check; a red run is a report to read, not a defect in
the commit it ran on. Its step summary lists each suite's result.

Broader gates are later-phase targets: a CI matrix (current TeX Live, optionally
the oldest supported release, a scheduled pre-release job); mandatory failure on
new unexpected warnings, missing/substituted font faces, semantic extraction
differences, ordered-block failures, unembedded meaningful fonts, `qpdf --check`
errors, or visual clipping.

Run the full suite, not only unit tests, after changes to: fonts or font versions;
`fontspec` options; section or entry formatting; box, list, header, footer, or
page-break code; hyperlink or icon packages; tagged-PDF settings; bibliography
styles **(planned)**; minimum LaTeX version; the TeX Live image; or any dependency
that affects output.

### What actually gates a merge

Branch protection on `main` is the `Protect Main` **ruleset**, not classic
branch protection, so read it with `gh api repos/<owner>/<repo>/rulesets` rather
than from the older branch-protection endpoint or from this paragraph. As last
derived, it requires a pull request, allows only merge commits, requires
**zero** approving reviews, forbids deletion and non-fast-forward pushes, and
requires a named list of job contexts to pass against an up-to-date branch.
Green CI is therefore the merge gate; a branch that is not close-out complete
when it goes green is one that can be merged incomplete. A job its `if:` skips
on a docs-only pull request reports as skipped, and a skipped required check
counts as passed, so that pull request merges on `lint` alone. The `examples`
matrix cannot report that way: skipped, it never expands, and none of its five
names appears. The `examples-docs-only` job reports them on such a pull request,
without building anything.

**How many contexts, and which, is a question for the ruleset and not for this
paragraph.** The list is not the workflow's job count — a job may exist without
being required, which is the state every new check passes through under the rule
below. Read it:

```bash
gh api repos/amirhs1/CareerDossierTeX/rulesets \
  --jq '.[] | select(.name=="Protect Main") | .id'
gh api repos/amirhs1/CareerDossierTeX/rulesets/<id> \
  --jq '[.rules[] | select(.type=="required_status_checks")
         | .parameters.required_status_checks[].context]'
```

A number written here instead would be wrong on the day someone adds a check.
That is not hypothetical: this paragraph said sixteen, named `manual` as the job
that was deliberately not yet required, and was falsified within the hour when
the maintainer required it (#451).

A required context is a job's display name. In a matrix job that is each
entry's `name:`, which defaults to the job id with the matrix values in
parentheses. The `examples` matrix sets `name: ${{ matrix.check }}`, so its
entries report as `resume`, `letter`, `cv`, `academic-letter`, and
`statement`, the names the separate jobs had. Renaming an entry renames a
required check: change the ruleset in the same window, and the `check` list of
`examples-docs-only` in the same commit, or every pull request waits on a name
that no longer reports.

`Protect Main` covers branches only. A second ruleset, which targets tags,
covers the release tags (`v*`); read its rules the same way, by its target and
not from this paragraph:

```bash
gh api repos/amirhs1/CareerDossierTeX/rulesets \
  --jq '.[] | select(.target=="tag") | {name, enforcement, rules: [.rules[].type]}'
```

Do not require a status check in the ruleset until that check has completed
successfully at least once. Once it has, delete the "this is a new check"
comment that guarded it in `.github/workflows/build.yml` — a comment that
outlives its condition reads as current policy.

### Pinned dependencies

Every third-party action is pinned to a full commit SHA and the TeX Live
container to an image digest, each with a comment naming the release it came
from. A mutable tag such as `:latest` or `@v4` lets an upstream retag silently
change what runs, which would surface as an unexplained failure or an output
shift that looks like our bug.

The `toolchain` job records the toolchain a run actually used and uploads it as
the `toolchain-record` artifact. Its "Record toolchain versions" step, in
`.github/workflows/build.yml`, is the one list of what the record holds. Every
item on it is required: a recorded command that fails or finds nothing fails
the job. Read that artifact to learn which release a digest resolves to.

Two tools are pinned by version, in `build.yml`'s workflow-level `env:`,
which says how to move each:

- shellcheck, which `make lint` runs over the harness and actionlint over each
  `run:` block. The `lint` and `actionlint` jobs install one Ubuntu package
  version from the runner's signed archive, and fail unless that release is
  the one that runs; each prints it. A local `make lint` runs whatever
  shellcheck is installed.
- actionlint, which the `actionlint` job downloads from its GitHub release and
  checks against a pinned SHA-256 before unpacking, taken from the release's
  checksums file and matching GitHub's asset digest. The job prints its
  version and fails unless it is the pinned one.

Poppler and MuPDF are the exception to pinning: the jobs that extract text
install them from the container's Debian archive with `apt-get`, unpinned. The
record names the versions a run installed, so an extractor update that moves a
text baseline leaves a trace there.

`verapdf-scheduled.yml` additionally pins veraPDF itself to a commit SHA
rather than a container digest or action tag, because `veraPDF/veraPDF-apps`
publishes tags but no release binaries — there is no prebuilt artifact to pin
by digest. The commit SHA is immutable by construction; the workflow verifies
the checked-out commit matches the pin before building, and fails rather than
silently building an unpinned `HEAD` if a fetch ever resolved differently.

It pins what builds veraPDF too, in its workflow-level `env:` (#782): the
Temurin JDK and Apache Maven, each a tarball checked against its publisher's
checksum before unpacking, with both versions asserted; and the veraPDF
library version, which veraPDF-apps' pom gives only as a range. Its local
Maven repository is cached with `actions/cache`, keyed on every one of those
pins, so a moved pin starts a fresh cache; the build prints whether the
cache hit.

### Bumping the pinned TeX Live image

1. Read the latest `texlive-latest-scheduled` run: its step summary says
   which suites pass on `texlive/texlive:latest`, the image a bump moves to.
2. Resolve the new digest:

   ```bash
   docker buildx imagetools inspect texlive/texlive:latest --format '{{.Manifest.Digest}}'
   ```

3. Replace the digest in every `container:` line in
   `.github/workflows/build.yml` and `.github/workflows/verapdf-scheduled.yml`,
   and update the date comment at the top of each. `make lint` runs
   `tests/lint/run-texlive-digest.sh`, which fails while two workflows, or two
   jobs, name different digests.
4. Push the branch and read the `toolchain-record` artifact to confirm the
   TeX Live release the digest resolved to; record it in the PR.
5. Inspect the full suite. A bump is expected to be behavior-neutral. If a
   `.tlg` baseline or an extraction reference changes, that is a finding to
   investigate and report — never regenerate a baseline merely to turn the
   suite green (see `tests/README.md`, "Baselines are load-bearing").

## Release contributions

How a release is cut, and the gate it has to satisfy, are `MAINTAINING.md`,
"Release procedure" and "Release checklist".
`.agents/skills/draft-release/SKILL.md` says how the `CHANGELOG.md` section and
the release notes are written.
