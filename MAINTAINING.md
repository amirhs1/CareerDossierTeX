# Maintaining CareerDossierTeX

For the maintainer, and for whoever prepares a release with them: the ordered
procedure that cuts a release, what a release has to satisfy before it is
tagged, the steps that follow the tag, and what CTAN additionally requires of
the uploaded archive at `v1.0.0`. It is the one file that answers "is this
releasable yet" and "what do I do next". An issue's milestone owns which
release a change belongs to; `.agents/skills/draft-release/SKILL.md` owns how
`CHANGELOG.md` sections and the GitHub Release notes are written; and
`AGENTS.md`, "Git", owns which acts are the maintainer's alone. This file
points to them and restates none of them.

The checks below reference `ARCHITECTURE.md`, "Text extraction and tagging",
for the font, extraction, and tagging policy each one asserts, and
[`tests/README.md`](tests/README.md) for the suites that run them.

## Release procedure

The steps in order. Anyone with write access can run the steps not marked
**maintainer**; those are reserved to the maintainer (`AGENTS.md`, "Git"). An
agent runs steps 2, 6, and 7 through the `draft-release` skill, which drafts
and never publishes; a person follows the same steps of that skill by hand.
`<version>` is `<MAJOR>.<MINOR>.<PATCH>`, chosen by the maintainer, and
`<date>` is the release date, `YYYY-MM-DD`.

1. **Scope.** Every issue in the release's milestone is closed except the
   `[release]` issue, and `main`'s CI is green. Update `main` and start from a
   clean tree:

   ```bash
   git switch main
   git pull --ff-only
   git status --short
   ```

   The last command prints nothing.
2. **Branch and changelog.** Create the release-preparation branch from
   `main`, with the type `release` (`CONTRIBUTING.md`, "Names"), and write the
   `CHANGELOG.md` section and the release notes on it: the `draft-release`
   skill's steps 2 to 6. A rename also adds its entry in the manual's section
   "Upgrading from an earlier release".
3. **Version and date.** On the same branch, write `<version>` and `<date>`
   in every place that names the current release:
   - the `\ProvidesExplPackage` or `\ProvidesExplClass` line of every file
     `manifest.txt` lists;
   - `\CDossierManualVersion` and `\CDossierManualDate` in
     `doc/careerdossier.tex`;
   - `README.md`, its status line and "Releases";
   - `README.md`, "Supported releases", the "Verified against" column: the CI
     versions from the `toolchain-record` artifact of `main`'s latest CI run,
     and the local ones from the TeX Live that step 4 runs on;
   - `README-CTAN.md`, its version line, which `make ctan-lint` holds to the
     declarations;
   - `CONTRIBUTING.md`, "Phase numbering convention", the release's row in
     the phase table.

   `make lint` checks that the declarations agree with each other and with the
   manual. Nothing checks them against the tag, so read the diff.
4. **Verify.** On the branch, run the full suite and the two builds a release
   ships:

   ```bash
   make check FULL=1
   make examples
   make manual
   ```

   The suite passes as it stands: a release adds no coverage of its own.
   Open `build/manual/careerdossier.pdf` and confirm that its title page
   states `<version>` and `<date>`, and that the manual and `README.md`
   describe what the release supports. `LICENSE` is unchanged, and
   `manifest.txt` lists the files the release ships. Then work through
   "Release checklist" below. At `v1.0.0` and after, that includes its "CTAN"
   group and `make ctan`, whose archive is extracted and read by hand
   ("Building the archive").
5. **Pull request.** Open the release-preparation pull request. Its required
   checks pass, and the **maintainer** merges it.
6. **Release commit.** Update `main` and record the merge commit, the commit
   the tag goes on: the `draft-release` skill, step 7.
7. **Draft the GitHub Release** on that commit, unpublished: the
   `draft-release` skill, step 8.
8. **Attach the manual.** With `HEAD` still at the SHA step 6 printed, build
   `careerdossier.pdf` from a clean tree and attach it to the draft:

   ```bash
   git rev-parse HEAD
   make clean
   make manual
   gh release upload v<version> build/manual/careerdossier.pdf
   gh release view v<version> --json assets --jq '.assets[].name'
   ```

   The last command lists `careerdossier.pdf`. Selected example PDFs from
   `make examples` may be attached the same way (`CONTRIBUTING.md`,
   "Generated files").
9. **Tag** (**maintainer**). Create the annotated tag on the release commit,
   check it, then push it:

   ```bash
   git tag -a v<version> <full SHA> -m v<version>
   git rev-parse 'v<version>^{commit}'
   git push origin v<version>
   ```

   The second command prints the SHA from step 6. A pushed `v*` tag is
   neither moved nor deleted ("After the tag").
10. **Publish** (**maintainer**). Read the draft once more, its notes and its
    assets, and publish it from the release's page on GitHub.
11. **After the tag.** Work through "After the tag" below.
12. **CTAN** (**maintainer**, `v1.0.0` and after). Submitting the archive is
    the maintainer's decision (`AGENTS.md`, "Settled decisions"); nothing in
    this procedure submits it. "Upload metadata" lists what an upload needs.

## CTAN readiness

Planned for `v1.0.0`. CTAN's requirements govern the uploaded archive, not the
development repository. As of July 2026 the core expectations, verified against
[CTAN's upload guidance](https://ctan.org/help/upload-pkg?lang=en), include:

- one `.zip`, `.tar.gz`, or `.tgz` archive;
- a top-level directory named for the package;
- a top-level `README`/`README.txt`/`README.md`, ASCII or UTF-8 (no BOM), in
  English, with a short introduction, the licence, and the author's name and
  contact;
- a version identifier for the submission, for which the top of the README is
  one accepted place
  ([upload addendum](https://ctan.org/file/help/ctan/CTAN-upload-addendum),
  "Version identifier");
- PDF documentation together with its source;
- no files that can be generated from other files, except the PDF documentation
  and derived fonts.

The PDF documentation is `careerdossier.pdf`, built by `make manual` from the
committed `doc/careerdossier.tex` (#263). The source is tracked and the PDF is
not, so the archive is what carries both.

Handwritten `.sty`/`.cls` files are source and are included as-is; a `.dtx`/`.ins`
workflow is optional. CTAN in fact discourages *generated* `README` and `.ins`
files because they tend to go stale against their source. There is no need to
migrate to `.dtx`, and the archive is generated from the handwritten source as
it stands.

### Building the archive

```bash
make ctan
```

Configured in `build.lua` under "CTAN packaging" (#264); `make ctan` is the
entry point and `l3build ctan` is what it runs. That command runs the `l3build`
regression suite first and skips the zip stage when it fails, so an archive only
ever exists for a tree that passed — but it does **not** run the shell-driven
suites, so a release still needs the full local run, `make check FULL=1`.

It produces `build/distrib/ctan/careerdossier/`, one top-level directory holding
every package and class `manifest.txt` lists, `README.md` (the repository's
`README-CTAN.md`, which l3build renames; the repository's own `README.md` does
not ship), `LICENSE`,
`CHANGELOG.md`, `manifest.txt`, `templates/` with one template per class
(#280), and `doc/` with the manual's source and the PDF typeset from it. Two artifacts land outside `build/` because l3build puts them
there — `careerdossier-ctan.zip` at the repository root and
`doc/careerdossier.pdf` beside its source. Both are ignored by `.gitignore`, and
`make clean` removes both.

`make ctan-lint` checks the configuration, and `make check` dispatches it on
every run ([`tests/README.md`](tests/README.md#ctan-packaging-lint), "CTAN packaging
lint"). It exists because `l3build ctan` cannot: its file lists are
globs, and a glob matching nothing builds an archive missing that file and exits
0. The lint asserts what was configured, not what was produced.

`make ctan` then runs `tests/lint/run-ctan-archive.sh` over the archive it
built, against the file rules of CTAN's upload addendum: one top-level
directory, one README, no duplicate, empty, or stray system file, portable
names, and no executable ([`tests/README.md`](tests/README.md#ctan-archive-lint),
"CTAN archive lint"). Extracting and reading the archive is still required
before upload: the check reads names, sizes, and modes, not what the files
say.

### TDS packaging

`packtdszip = false`, set explicitly rather than left to l3build's identical
default so that the decision has a value to point at. The package installs as
twelve files into `tex/latex/careerdossier/` with no scripts, fonts, or
generated assets to place, so CTAN's installers derive that tree from the
archive without help. `.tds.zip` is optional and, for a package without an elaborate install,
generally unnecessary.

### Name and filename availability

CTAN requires both a free package *name* and filenames unique across TeX Live.
Both were checked; re-run them before upload, because either can be taken by a
package published in between.

| Check | Command or source | Result |
|---|---|---|
| Package name | `ctan.org/pkg/careerdossier` | 404 — free (2026-08-05, re-confirmed 2026-08-17) |
| Package name | `ctan.org/pkg/careerdossiertex` | 404 — free (2026-08-05, re-confirmed 2026-08-17) |
| Index scan | `ctan.org/json/2.0/packages`, 7037 packages, `career`/`dossier` in `key` or `name` | no matches (2026-08-17; 7027 packages, same result, 2026-08-05) |
| Filenames | `kpsewhich careerdossier-*.sty careerdossier-*.cls` from **outside** the repository, TeX Live 2026 | nothing found (2026-08-17) |
| Filenames | `find "$(kpsewhich -var-value TEXMFDIST)" -iname 'careerdossier*'`, and grep of `texlive.tlpdb` | no matches (2026-08-17) |

Nearest neighbours by subject are `curriculum-vitae`, `resumecls`,
`simple-resume-cv`, `moderncv`, `gradstudentresume`, `jsonresume`, and
`pats-resume`; none shares a filename.

Give each probe a control, and prefer a control that is *present*. A 404 and a
failed fetch read alike, and an empty grep is the same shape whether the index
was searched or never downloaded — so the name probe is run against
`ctan.org/pkg/moderncv` (200), the index scan against `moderncv`, `resumecls`,
and `lua-ul` (all found), and `kpsewhich` against `article.cls` and
`moderncv.cls` (both found). Without them "no matches" is not evidence.

Run the `kpsewhich` check from a directory outside this repository. Run inside
it, every name resolves to `./careerdossier-*.sty` — the repository's own copy —
and the check reports a collision that does not exist.

### The Overleaf route

Overleaf has no personal `texmf` tree, so it exercises `README.md`'s "Route 1"
mechanism: the class files sit in a flat directory beside the document, and
`latexmk -lualatex` drives the build. That mechanism was run against the
extracted archive on 2026-08-17 — the ten Work files from
`build/distrib/ctan/careerdossier/`, an example document and its profile beside
them, `TEXINPUTS` emptied and `TEXMFHOME` pointed at a nonexistent path — and
`latexmk -lualatex` produced the resume, resolving every class and package from
that directory.

**That is the route's mechanism, not Overleaf.** Overleaf pins its own TeX Live
release and its own `latexmk`, and neither can be checked from here. The
checklist item below stays open until someone uploads the extracted archive into
an Overleaf project, sets the compiler to LuaLaTeX, and compiles.

### Upload metadata

`uploadconfig` in `build.lua` carries the CTAN upload form: package name,
version, author, licence `lppl1.3c`, summary and description, topics, repository,
bug tracker, and support channel. The version is **derived from the Work** rather
than restated, so it cannot disagree with the `\ProvidesExpl*` declarations the
version lint holds equal.

Two fields need a decision at upload time rather than in the file:

- **`email` is deliberately absent.** CTAN requires a reachable address for the
  uploader and this repository publishes only a GitHub noreply address, so an
  upload cannot complete from a checkout alone. Supply it on the command line —
  `l3build upload --email <address>` — without editing `build.lua`.
- **`update = false`** declares a new package. Flip it at the first revision.

`ctanPath` is `/macros/luatex/latex/careerdossier`: LuaLaTeX-only packages are
filed there rather than under `macros/latex/contrib` (confirmed against
`ctan.org/pkg/lua-ul`, filed there for the same reason). CTAN staff may reassign
it on upload.

Nothing here uploads, and nothing should. `AGENTS.md`, "Git", reserves release
publication to the maintainer, and a CTAN upload cannot be withdrawn the way a
GitHub release can. Verify the archive manually before upload.

### Licence and fonts

- LPPL 1.3c or later is conventional for LaTeX code; `manifest.txt` records
  the project's licence, maintenance status, and maintainer.
- Give documentation and examples explicit licence terms.
- Do not assume a font licence permits bundling merely because the font is free to
  use in documents. List every bundled asset and its licence, and keep third-party
  notices and source links.

### Versioning and maintenance

- Keep release date and version synchronized across source, documentation, README,
  and CTAN metadata.
- Maintain a changelog that calls out extraction or rendering changes.
- State the minimum LaTeX release and TeX Live versions.
- Provide a public bug tracker and repository.
- Document deprecations before removing public interfaces, and add a regression
  test for each fixed parsing bug.

## Release checklist

> This is the full CTAN-quality release checklist, targeted at `v1.0.0`.

### Document output

- [ ] Single-column output is the default.
- [ ] Essential content appears in the document body.
- [ ] Headings are conventional and extract correctly.
- [ ] Dates remain associated with the correct entry.
- [ ] Links retain useful visible text.
- [ ] Bullets are standard list constructs.
- [ ] No icon, table, graphic, or colour carries unique meaning.
- [ ] No hidden or mismatched text exists.

### LuaLaTeX and fonts

- [ ] Wrong engines fail early with a useful message.
- [ ] Default fonts are reproducible and legally distributable.
- [ ] Upright, bold, italic, and bold italic are explicit.
- [ ] No per-word `/ActualText` spans are present
      (`ARCHITECTURE.md`, "What a file claims about its own text").
- [ ] Ligature and alternate-feature policy is documented.
- [ ] Font versions are recorded and all meaningful fonts are embedded.
- [ ] Every declared face is a real face: no silent synthetic bold or italic is
      being substituted for one the family does not supply.
- [ ] Embedded fonts are subset as expected.
- [ ] A font version that changed since the last release has had its baselines
      reviewed afresh, not carried forward.

### Extraction

- [ ] Ground-truth text round-trips through Poppler.
- [ ] Ground-truth text round-trips through a second, non-Poppler consumer
      (PDFKit on macOS), because Poppler recovers spacing that others do not.
- [ ] The output contains no `/ActualText` spans
      (`ARCHITECTURE.md`, "What a file claims about its own text").
- [ ] Default and `-layout` extraction have been inspected.
- [ ] The `last checked` date on every entry in "External references", below,
      has been refreshed this cycle, or the entry
      re-verified and the date advanced. Vendor guidance and limits change
      without notice, and a stale date is the only signal that one was missed.
- [ ] Punctuation, accents, symbols, URLs, and ligature sequences pass.
- [ ] Ordered-block assertions pass.
- [ ] Copy/paste passes in at least two independent PDF engines.
- [ ] A real portal preview has been checked when feasible.

### Accessibility and rendering

- [ ] The default `hyperref` metadata route and the separate opt-in
      `\DocumentMetadata` tagging route are documented.
- [ ] Tagged fixtures pass structure, artifact, and extraction checks, and the
      untagged path is unchanged.
- [ ] The five UA-2 fixture variants pass veraPDF, and the reports and toolchain
      record from that run were reviewed
      (`tests/tagging/reports/`, regenerated by `make tagging`).
- [ ] At least one macOS and one Windows screen-reader reading-order check is
      recorded, or the release explicitly states which one is outstanding
      ([`tests/README.md`](tests/README.md#screen-reader-reading-order-checks)).
- [ ] No PDF/UA or WCAG claim is made beyond what a validator run and manual
      inspection actually covered, and the fixtures that were validated are named.
- [ ] Rendered pages have no clipping, overlap, missing glyphs, or bad page breaks,
      and output is legible in grayscale and at high zoom.

### Package quality

- [ ] Public API is semantic and documented; internal names are namespaced.
- [ ] Current l3keys options and kernel hooks are used where appropriate.
- [ ] Errors and warnings are actionable.
- [ ] Every fixed bug has a regression test.
- [ ] User and programmer documentation build cleanly; changelog and version
      metadata agree. `make manual` builds the user manual, and `make lint`
      asserts that the release it declares matches the Work's.

### CTAN **(v1.0.0)**

- [ ] README, licence, PDF manual, and documentation source are present —
      `careerdossier.pdf` and `doc/careerdossier.tex`, the PDF built from that
      source rather than from anything else.
- [ ] Archive has one correctly named top-level directory.
- [ ] No temporary or prohibited generated files are included.
- [ ] Font and asset licences have been audited.
- [ ] The archive installs and compiles on Overleaf, which has no personal
      `texmf` tree — `README.md`'s "Route 3 — Overleaf" is the route it must
      satisfy.
- [ ] The package name and the `careerdossier-*` filenames are still free
      ("Name and filename availability" above); the `kpsewhich` check was run
      from outside this repository.
- [ ] `uploadconfig`'s two upload-time fields are settled: an `email` for the
      uploader, and `update` matching new-versus-revision.
- [ ] `make check`, documentation build, and `make ctan` pass, and the final
      archive has been extracted and inspected by hand — one top-level
      directory, README with licence and version, no prohibited generated
      files, and a document that builds from the extracted tree.

### After the tag

- [ ] The `[release]` issue is closed by hand once the tag is pushed
      (`CONTRIBUTING.md`, "2. Every pull request links an issue, with three
      exceptions").
- [ ] A pushed release tag is neither deleted nor moved. The tag ruleset
      blocks both until the maintainer disables it (`CONTRIBUTING.md`, "What
      actually gates a merge").

## External references

The outside sources behind `ARCHITECTURE.md`, "Text extraction and tagging",
with the date each was last checked. The release checklist's "Extraction"
section refreshes them every cycle.

- [LaTeX package/class tagging status](https://latex3.github.io/tagging-project/tagging-status/)
  — last checked 2026-11-20
- [`fontspec` documentation and package record](https://ctan.org/pkg/fontspec)
  — last checked 2026-11-20
- [Inter issue 774: XeLaTeX text-extraction regression](https://github.com/rsms/inter/issues/774)
  — last checked 2026-11-20
- [Checking PDF encoding and ToUnicode](https://stackoverflow.com/questions/53890212/how-to-check-if-encoding-and-tounicode-are-properly-done-for-a-pdf)
  — last checked 2026-08-26
- [Greenhouse: unsuccessful resume parse](https://support.greenhouse.io/hc/en-us/articles/200989175-Unsuccessful-resume-parse)
  — last checked 2026-11-20
- [Lever: understanding resume parsing](https://help.lever.co/hc/en-us/articles/20087345054749-Understanding-resume-parsing)
  — last checked 2026-08-26
- [MIT: make your resume ATS-friendly](https://capd.mit.edu/resources/make-your-resume-ats-friendly/)
  — last checked 2026-11-20

---

*Part of CareerDossierTeX. Licensed under LPPL 1.3c. Maintainer: as `manifest.txt` names.*
