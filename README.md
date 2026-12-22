# CareerDossierTeX

CareerDossierTeX is an open-source LuaLaTeX toolkit for creating consistent
resumes, cover letters, academic CVs, and statements. One shared profile and
design system keep contact details and formatting the same across documents,
while content stays separate from presentation.

For people using the toolkit: what it supports today, how to install and build,
and the options at a glance. The PDF manual — `make manual`, or the
`careerdossier.pdf` attached to a release — is the complete interface
reference; [`CONTRIBUTING.md`](CONTRIBUTING.md) is for people changing the
code.

> **Status:** `v0.12.0 — Pre-freeze Corrections` is the current published
> release. It fixes the defects and settles the public names that the
> 2026-11-07 repository review found, before `v1.0.0` freezes the interface,
> because after the freeze each such change would need a major release.
>
> **Six breaking changes, each with its recipe.** `\CDossierLinkColor` is
> removed, and `\CDossierListOrphanPenalty` is renamed
> `\CDossierListInteriorPenalty`. An unknown field name in
> `\CDossierFieldValue`, a key on a statement's `\CDossierSection`, and a
> `\CDossierHeaderLine` outside a header stack now stop with an error. A
> section heading needs nine lines of room instead of four, so one near the
> foot of a page moves to the next page with its first entry.
>
> **Added:** `\CDossierListEdgeKeepPenalty`, and a "Troubleshooting" section in
> the manual. **Fixed:** nested `CDossierItemize` lists and item labels; the
> publication list's label width, `doi:` prefixes, and doubled periods; blank
> letter fields; stored text in the PDF `/Title` and `mailto:` targets;
> `mailto:` and `tel:` link values; and, in tagged output, the separators
> VoiceOver read on a statement's application line and in an
> `entrymeta=inline` entry heading. The minimum LaTeX kernel is now
> `2024-11-01`. The manual's section "Upgrading from an earlier release" gives
> the upgrade path.
>
> Before `v1.0.0` the public interface may still change between minor versions;
> such changes are recorded in [`CHANGELOG.md`](CHANGELOG.md) and in the
> manual's section "Upgrading from an earlier release".

## What it provides

### Support matrix

| Capability | Current support | Notes |
|---|---|---|
| Industry resume | Supported | Under `medium=print`, multi-page output gains a continuation header and folios; one-page output stays clean |
| Industry cover letter | Supported | `family=industry` remains the default; shared multi-page furniture applies |
| Academic CV | Supported | Multi-page layout; under `medium=print` it carries running headers and folios, and one-page folios are suppressed |
| Academic cover letter | Supported | Select with `family=academic`; shares the cross-class page furniture |
| Statement documents | Supported | Default interest type plus six specialized types; calibrated header/prose rhythm and shared multi-page furniture apply |
| Manual publication lists | Supported | No BibLaTeX or Biber required |
| External bibliography | Optional | Fixed BibLaTeX/Biber profile |
| Shared profile metadata | Supported | Includes optional Scholar, ORCID, affiliation, header-note, and document-language fields |
| Language | English | Farsi, bilingual, and RTL support is dropped |
| Engine | LuaLaTeX | XeLaTeX and pdfLaTeX are unsupported and error early |
| Tagged PDF | Opt-in preview | Off by default; see [Tagged PDF](#tagged-pdf-opt-in-preview) |
| Paper size | US Letter and A4 | `paper=letter` remains the default; `paper=a4` is opt-in |
| Body font | Serif and sans | `bodyfont=serif` remains the default; `bodyfont=sans` is opt-in |
| Output medium | Screen and print | `medium=screen` is the default and drops the running header and folio; `medium=print` keeps them |
| Entry-metadata de-emphasis | None, italic, gray, or both | `muted=plain` is the default and applies no de-emphasis; `muted=italic`, `muted=gray`, and `muted=both` opt into the styling |
| Theme | Monochrome | Color themes, named font combinations, and icons are unsupported |
| Continuous integration | Supported | Accumulated suites plus every shipped example |

Color themes, named font combinations, icons, alternate bibliography styles,
and languages other than English are not planned: see
[Standing non-goals](#standing-non-goals).

## Requirements

- LuaLaTeX (LuaHBTeX)
- `latexmk`
- A TeX Live or MiKTeX installation carrying `fontspec`, `geometry`,
  `hyperref`, `enumitem`, `xcolor`, `l3keys2e`, `lua-ul`, and the TeX Gyre
  fonts — all present in a full install of either distribution

Fonts are resolved by file name through `luaotfload`, so the build does not
depend on OS-installed fonts.

BibLaTeX and Biber are optional and are needed only by documents that load
`careerdossier-biblatex`. Manual publication lists and CVs without an external
bibliography do not require them.

CareerDossierTeX does not support XeLaTeX or pdfLaTeX. Compiling with either
stops with an actionable error naming LuaLaTeX. Users upgrading from `v0.2.x`
should read the manual's section "Upgrading from an earlier release".

### Supported releases

| Component | Minimum | Verified against |
|---|---|---|
| LaTeX kernel | `2024-11-01` | `2026-11-01` |
| TeX Live | 2024 — the release carrying that kernel | 2026 |
| Engine | LuaHBTeX (any release providing the above) | LuaHBTeX 1.24.0 |
| `pdfmanagement-testphase` (tagged preview only) | — | 0.97d (2026-10-06) |
| `tagpdf` (tagged preview only) | — | 1.0k (2026-12-14) locally; 1.0j (2026-11-15) in CI |

The two columns answer different questions, and the difference is deliberate.

**Minimum** is what the code declares. Every file of the Work carries
`\NeedsTeXFormat{LaTeX2e}[2024-11-01]`, so an older kernel names itself in a
LaTeX warning at the top of the log — the kernel treats this as a warning, not
an error, so the build continues and may then fail obscurely; the warning is
the thing to read first. MiKTeX is supported on the same terms — any release
shipping that kernel or newer.

**Verified against** is what the current sources were last built and tested on:
locally under TeX Live 2026 on macOS, and in GitHub Actions against a pinned
`texlive/texlive` image digest. Releases between the declared minimum and the
verified toolchain are expected to work and are **not** tested; a report from
one is welcome. The last two rows apply only to the opt-in tagged-PDF preview.

## Installation

CareerDossierTeX is not on CTAN yet, so there is no `tlmgr install` route.
Installing means putting the class and package files somewhere LaTeX searches,
after which `\documentclass{careerdossier-resume}` resolves.

**What to install** is the set of files listed under "The Work" in
[`manifest.txt`](manifest.txt): the `careerdossier-*.sty` packages and the
`careerdossier-*.cls` classes, all at the top level of the repository.
`manifest.txt` is the single definition of that set — copy what it lists rather
than any list repeated elsewhere, so that adding or removing a module cannot
leave these instructions stale. Nothing else in the repository is needed to
compile your own document; `examples/`, `tests/`, and the `Makefile` are for
reading the reference material and for developing the toolkit.

The three routes below install the same files and differ only in where they put
them. All of them still require LuaLaTeX — see "Requirements" above.

### Route 1 — beside the document

The simplest route, and the one that needs no configuration on any installation.
Copy the files into the same directory as your `.tex` file:

```bash
cp /path/to/CareerDossierTeX/careerdossier-*.sty \
   /path/to/CareerDossierTeX/careerdossier-*.cls .
```

LaTeX searches the document's own directory first, so the classes resolve with
no further step. This is per-document: each new document needs its own copy, and
updating means recopying into each.

### Route 2 — a local `texmf` tree

Install once for every document on the machine. Ask your installation where its
personal tree lives rather than guessing — the path differs by platform
(`~/Library/texmf` on macOS, `~/texmf` on Linux):

```bash
kpsewhich -var-value=TEXMFHOME
```

Then copy the files into `tex/latex/careerdossier/` beneath it:

```bash
mkdir -p "$(kpsewhich -var-value=TEXMFHOME)/tex/latex/careerdossier"
cp /path/to/CareerDossierTeX/careerdossier-*.sty \
   /path/to/CareerDossierTeX/careerdossier-*.cls \
   "$(kpsewhich -var-value=TEXMFHOME)/tex/latex/careerdossier/"
```

On TeX Live that is the whole step. `TEXMFHOME` is searched by directory scan
rather than through an `ls-R` index, so no `mktexlsr` or `texhash` run is
needed; running one is harmless but changes nothing. On MiKTeX, register the
directory as a user root and refresh the file name database through MiKTeX
Console — MiKTeX's own documentation is authoritative for that step, which was
not exercised here.

Update by replacing the files; uninstall by deleting the `careerdossier`
directory.

### Route 3 — Overleaf

Overleaf projects have no personal `texmf` tree, so route 1 is the one that
applies:

1. Upload the files into the project alongside your `.tex` file. Overleaf's
   *Upload* accepts a multiple selection, so they all go in one action.
2. Set the compiler to **LuaLaTeX** under *Menu → Compiler*. This is required
   rather than a preference: under pdfLaTeX or XeLaTeX the classes stop with an
   error naming LuaLaTeX.

Overleaf compiles through `latexmk`, which already reruns as often as the
auxiliary files require, so the two-pass note under "Quick start" is handled for
you there.

## Quick start

### 1. Create a shared profile

Save personal metadata in `examples/profiles/profile-english.tex`:

```latex
\CDossierSetup{
  name     = {Ada Lovelace},
  headline = {Data Scientist},
  email    = {name@example.com},
  phone    = {+1 555 555 5555},
  location = {Toronto, Ontario, Canada},
  website  = {example.com},
  linkedin = {linkedin.com/in/example},
  github   = {github.com/example}
}
```

Optional fields may be omitted. Contact separators adjust automatically when a
field is missing.

`note = {Available evenings and weekends}` adds one line of free text below the
contact line in the resume, cover-letter, and CV headers; without it, the
header ends at the contact line.

`linkedin`, `github`, and `scholar` also accept a bare handle —
`linkedin = {example}` displays and links `linkedin.com/in/example`. See the
manual for the accepted forms per key.

### 2. Create a resume

```latex
\documentclass[
  fontsize=11pt,
  margin=narrow,
  paper=letter,
  bodyfont=serif,
  medium=screen,
  muted=plain
]{careerdossier-resume}

\input{examples/profiles/profile-english.tex}

\begin{document}

\MakeCDossierHeader

\CDossierSection{Experience}

\begin{CDossierEntry}[
  title        = {Data Scientist},
  organization = {Example Organization},
  location     = {Toronto, Ontario},
  dates        = {2024--Present}
]
  \begin{CDossierItemize}
    \item Built and evaluated production machine-learning workflows.
    \item Communicated findings to technical and nontechnical partners.
  \end{CDossierItemize}
\end{CDossierEntry}

\end{document}
```

Every document class accepts `fontsize=10pt|11pt|12pt`,
`margin=normal|narrow`, `paper=letter|a4`, `bodyfont=serif|sans`,
`medium=print|screen`, and `muted=plain|italic|gray|both`. US Letter remains the
default.
The resume defaults to `11pt,narrow`; the CV, letter, and statement classes
default to `12pt,normal`. `normal` is one inch and `narrow` is half an inch.
One `fontsize` drives every type size and every structural gap, so the three
sizes are one design at three scales rather than three separate designs.

The prose classes default to `12pt` deliberately: at a one-inch margin that is
the only body size whose full-measure line lands near the conventional 45–90
character range. The resume instead keeps `11pt,narrow` for one-page capacity,
which runs long in full-width prose — see the manual for the measured figures
and when to override it.

`medium` names the output context and decides whether page furniture is
emitted. `screen` is the default and drops the running header and `Page N of M`
folio, because a PDF viewer already shows page position; it also underlines the
anchor text of a link you write with `\href`. `print` keeps the header and the
folio and leaves that text undecorated; pass `medium=print` for a document that
will be printed. Neither moves the text block, so switching `medium` cannot
reflow a document.

`muted` decides how de-emphasized runs are rendered: an entry's dates and
location, and the statement's application-context line. `plain` is the default
and leaves them upright and black, like the body text; `italic` sets them
italic and black; `gray` sets them upright in the muted color token
(`gray 0.30`, measured at 8.52:1 against white); `both` applies the italic and
the color together. Italic is harder to read at small sizes than a
high-contrast gray, but shape survives a photocopy that a gray level does not —
which is why this is a choice rather than a fixed decision. Under every value
the dates are also identified by their position and content, so color is never
the only carrier of meaning, and no extractor sees any difference.

Advanced users can call `\geometry{...}` after `\documentclass` for a custom
layout, but should not load the already-loaded `geometry` package again.

Build every document **twice**. Under `medium=print`, single-page folio
suppression and the `Page N of M` total both read the previous run's auxiliary
file, so a first build from a clean tree still shows a folio on a one-page
document. `latexmk` and the `make` targets below already rerun; a bare
`lualatex` call does not.

See the complete example in:

```text
examples/industry/resume-english.tex
```

### 3. The other document types

The remaining classes follow the same shape — load a class, set the profile,
render the header, write content. The manual walks each one through in full
under "Complete examples"; the shipped examples are complete working documents:

| Document | Class | Complete example |
|---|---|---|
| Cover letter | `careerdossier-letter` | [`examples/industry/letter-industry.tex`](examples/industry/letter-industry.tex) |
| Academic cover letter | `careerdossier-letter`, `family=academic` | [`examples/academic/letter-academic.tex`](examples/academic/letter-academic.tex) |
| Academic CV | `careerdossier-cv` | [`examples/academic/cv-academic.tex`](examples/academic/cv-academic.tex) |
| Academic CV with BibLaTeX | `careerdossier-cv` plus `careerdossier-biblatex` | [`examples/academic/cv-bibliography.tex`](examples/academic/cv-bibliography.tex) |
| Statements, seven types | `careerdossier-statement` | [`examples/statements/`](examples/statements/) |

Three things worth knowing before you open one:

- `family=academic` changes a letter's document-type metadata, not its layout.
  Both letter families use the same size, margin, prose rhythm, and continuation
  furniture.
- The CV adds a dependency-free publication list, `CDossierPublications`, and an
  optional BibLaTeX and Biber profile in `careerdossier-biblatex`. A CV that does
  not load that package builds without either tool.
- A statement selects one of seven types with `type=`. Every type requires
  `name` and `email`, and `type=artist` also requires profile `website`. Omit
  `type=` for a statement of interest.

To start a document from a skeleton rather than an example, copy one of the
four files in [`templates/`](templates/), one per class. Each block in it is
marked `Required:` or `Optional:`, and the release archive ships the folder;
[`examples/README.md`](examples/README.md), "Templates", says more.

`\CDossierSubsection` is available in the resume and the CV as the level between
a section and an entry — `Publications` split into journal, conference, and
preprint, or `Experience` into industry and academic — so a group need not be
promoted to a ruled section of its own.

## Tagged PDF (opt-in preview)

CareerDossierTeX can emit tagged semantic structure under LuaLaTeX. It is **off
by default**. Opt in with `\DocumentMetadata` before `\documentclass`:

```latex
\DocumentMetadata{lang=en, tagging=on}
\documentclass[fontsize=11pt, margin=narrow]{careerdossier-resume}
```

One shipped example is built this way so the opt-in is visible where users
start:
[`examples/industry/letter-industry.tex`](examples/industry/letter-industry.tex)
carries the `\DocumentMetadata` line above, and its source comment explains what
tagging does and what is not being claimed. Every other example stays on the
default untagged path.

When tagging is on, section headings, lists, paragraphs, and links are exposed
as structure, while decorative rules, contact separators, and running page
furniture are marked as layout artifacts. No public command or class option
changes. In the test fixtures, a tagged build puts every word where the
untagged build of the same source puts it, so turning tagging on does not
repaginate them.

**What is and is not claimed.** This is a tested preview for five profiles
covered by fixtures — industry resume, industry letter, academic CV, academic
letter, and statement. Those fixtures assert that a structure tree exists and
check heading, link, and artifact structure plus text extraction and
tagged-versus-untagged geometry; list checks apply to the resume and CV.

Those five profiles were independently verified: each passes the **veraPDF**
PDF/UA-2 validator, and their text extraction agrees across **Poppler, MuPDF,
and Apple PDFKit**. A **macOS VoiceOver** reading-order pass covered the four
`v0.4.0` profiles and confirmed that headings, lists, and links are announced
correctly while decorative rules and repeated page furniture stay silent. The
statement fixture's pass on 2026-11-20 heard the separator on its application
line announced on an earlier build; after the fix, a re-listen the same day
found it silent. The screen-reader procedure and its recorded result are in
[`tests/README.md`](tests/README.md#screen-reader-reading-order-checks); the
toolchain each run was measured on is written to `tests/tagging/reports/`.

That automated verification covers **those five fixtures only**. It is **not**
a PDF/UA, WCAG, ATS, or general accessibility conformance claim, it does not
extend to arbitrary user documents, and it is not a reason to enable tagging by
default. A document with different content, packages, or graphics is unverified
until it is itself verified. No Windows screen-reader check has been performed
— NVDA coverage is tracked in
[issue #96](https://github.com/amirhs1/CareerDossierTeX/issues/96).

## Build

Compile the supported examples with LuaLaTeX:

```bash
latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/industry/resume-english.tex

latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/industry/letter-industry.tex

latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/academic/cv-academic.tex

# Optional BibLaTeX/Biber example; latexmk runs Biber automatically.
latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/academic/cv-bibliography.tex

latexmk -lualatex -interaction=nonstopmode -halt-on-error \
  examples/academic/letter-academic.tex

# Build every statement example through the repository target.
make statements
```

The repository `Makefile` builds every example:

```bash
make
```

The manual is built the same way, and lands in `build/manual/`:

```bash
make manual
```

Run `make help` for the full target list.
[`examples/README.md`](examples/README.md) says what each example is and how to
build a copy of one outside the repository.

A configuration is supported only after its examples compile locally and in
GitHub Actions.

### Troubleshooting

The manual's "Troubleshooting" section, in
[`doc/careerdossier.tex`](doc/careerdossier.tex), covers the three failures
that come from the TeX installation rather than from a document: a TeX Gyre
font that cannot be found, blank pages or no usable `luaotfload` font cache
(`nullfont` in the log), and an empty bibliography because Biber did not run.

## Development and testing policy

CareerDossierTeX is test-driven where practical and test-as-you-go always. Every
behavior change adds or updates the relevant automated test in the same pull
request; known tests are not deferred to a testing pass at the end of a
milestone. When practical, write the test first and confirm that it detects the
missing or incorrect behavior before implementing the change.

All committed test fixtures, baselines, and runners live under `tests/`, grouped
by purpose. Files under `examples/` teach users and may also be compiled by CI,
but examples do not replace focused regression, smoke, error-path, extraction,
or layout-stress tests.

Run every local suite — the lints, regression, extraction, smoke, layout,
bibliography, link-integrity, metadata, link-annotation, tagging, and example
suites — with:

```bash
make check FULL=1
```

Without `FULL=1`, a change that touches only documentation runs only the lints.
CI also builds the manual and checks its own workflow files and each commit's
trailers, which `make check` does not.

`make check` runs its targets four at a time. A push does not need it: the
required checks CI runs on every pull request are the gate, and the full local
run is due before a release and after a TeX Live update. `make check-serial`
runs the same targets singly when a deterministic pass is worth more than the
wall clock, and `tests/README.md`, "The full run, and the serial path", says
when each is worth reaching for.

`make help` lists every individual target, `make clean` removes the generated
files afterwards, and the `Makefile`'s `CHECK_TARGETS` variable is the
authoritative suite list. A local suite and its CI job are equivalent, though a
few jobs invoke the suite runner under `tests/` directly rather than through the
target that wraps it.

The full suite requires `l3build` and `pdftotext` (Poppler) in addition to
LuaLaTeX and `latexmk`. Because it exercises the optional bibliography profile,
it also requires BibLaTeX and Biber: without them the bibliography suite fails
and says what is missing. Ordinary resume, letter, and no-BibLaTeX CV builds
need neither.

Release preparation reruns the accumulated suite. It is a final verification
gate, not the stage where feature tests are first created. See
[`CONTRIBUTING.md`](CONTRIBUTING.md) for the full workflow.

## Documentation

- [`doc/careerdossier.tex`](doc/careerdossier.tex): the PDF manual — public
  classes, options, keys, commands, environments, tokens, and errors. Build it
  with `make manual`, or take `careerdossier.pdf` from a release
- [`ARCHITECTURE.md`](ARCHITECTURE.md): module boundaries and internal design,
  including the text-extraction and tagging rules
- [`CONTRIBUTING.md`](CONTRIBUTING.md): issue, branch, commit, and pull-request
  workflow, and the names each takes
- [`tests/README.md`](tests/README.md): the test suites, review targets, and
  coverage expectations
- [`SECURITY.md`](SECURITY.md): how to report a vulnerability privately, never
  in a public issue
- [`AI-POLICY.md`](AI-POLICY.md): AI-assisted contribution policy:
  verification, disclosure, and accountability
- [`AGENTS.md`](AGENTS.md): the operating contract for coding agents
- [`MAINTAINING.md`](MAINTAINING.md): how a release is cut, the per-release
  gate, and the CTAN packaging requirements
- [`CHANGELOG.md`](CHANGELOG.md): release history and user-visible changes

Only behavior documented in the manual and covered by the relevant tests and
supported examples should be treated as supported.

## Releases

The current release is:

```text
v0.12.0 — Pre-freeze Corrections
```

Source archives and selected example PDFs are available through GitHub Releases.

## Roadmap

Everything in the support matrix above is in the current release, named under
[Releases](#releases). One release remains planned: `v1.0.0` declares the
public interface stable and fully documented, after every file is reviewed.
Nothing is scheduled after that.

Each release's scope is its
[milestone](https://github.com/amirhs1/CareerDossierTeX/milestones), and
`CONTRIBUTING.md`, "Phase numbering convention", lists every release with its
goal, status, and phase, including the two milestones closed without shipping.

### Standing non-goals

These hold for the project, not for one release:

- **Farsi, bilingual, and right-to-left documents.** Dropped on 2026-07-16.
- **Colour themes, named or per-role font combinations, and icons.** Deferred
  on 2026-07-22. `theme=monochrome` is fixed.
  `v1.1.0 — Themes and Font Families` was closed empty on 2026-08-05, and
  [issue #120](https://github.com/amirhs1/CareerDossierTeX/issues/120) carries
  no milestone deliberately.
- **Engines other than LuaLaTeX.** XeLaTeX and pdfLaTeX fail early with an
  actionable diagnostic.
- **Tagging enabled by default.** Tagged structure stays opt-in through
  `\DocumentMetadata{tagging=on}`, and the untagged path is unchanged by it.
- **PDF/UA, WCAG, or broad ATS conformance claims** for arbitrary user
  documents. What the test fixtures verify is claimed no more widely than
  those fixtures.
- **Alternate bibliography or citation styles**, and **automatic import from
  ORCID, Scholar, DOI services, or external APIs.**
- **Uploading to CTAN.** `make ctan` builds and inspects the archive;
  submission is a separate, maintainer-only act.

## Contributing

Focused bug reports, feature proposals, documentation improvements, and pull
requests are welcome. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) before opening
a pull request.

Three rules shape how work is divided here:

- every issue carries a release milestone and hangs off that release's epic;
- every pull request links an issue, except a revert, a release chore, or a
  CI/tooling repair, which state their rationale in the pull request body;
- every pull request comes from a focused branch and is one self-contained
  change, usually one issue.

See [Work item structure](CONTRIBUTING.md#work-item-structure) for the full
statement and the reasoning behind each.

## AI assistance

I use AI tools in this project. Each part has a tier, set by whether I can
evaluate AI output there. The table records the checks or human review applied
to each part:

- **Instrumented** — I could write it myself. AI is used for review,
  refactoring, and alternative implementations, not first drafts of core logic.
- **Supervised** — AI drafts; I read every line and set the acceptance criteria
  and test values.
- **Delegated** — AI generates; I can't fully evaluate it. It is covered by
  tests, kept isolated and low-risk, and not presented as my work.

| Part                                                    | Tier       | Checks or human review                                                                      |
| ------------------------------------------------------- | ---------- | ------------------------------------------------------------------------------------------- |
| `careerdossier-*.sty` (packages)                        | Supervised | `regression`, `smoke`, `layout`, `extract-test`, and `tagging` checks; line-by-line review  |
| `careerdossier-*.cls` (document classes)                | Supervised | `smoke`, `layout`, and the example-build checks; line-by-line review                        |
| `tests/`, `Makefile`, `build.lua`, `.github/workflows/` | Supervised | All required checks; line-by-line review                                                    |
| `doc/`, `examples/`                                     | Supervised | `lint`, `manual`, and the example-build checks; line-by-line review                         |

Work that touches security, credentials, private data, or published results, or
that can block a merge, is never Delegated. Where a tier is unclear, I treat the
part as Supervised. Tiers last reviewed: 2026-10-03.

Rules for contributors: [`AI-POLICY.md`](AI-POLICY.md). Instructions for AI
agents: [`AGENTS.md`](AGENTS.md).

## License

CareerDossierTeX is distributed under the LaTeX Project Public License, version
1.3c or, at your option, any later version.

The project has LPPL maintenance status `maintained`. The current maintainer is
Amir Sadeghi.

See [`LICENSE`](LICENSE) for the complete license text. Documents and PDFs
produced with CareerDossierTeX are not required to use the LPPL merely because
they were created with these classes.
