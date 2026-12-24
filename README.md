# CareerDossierTeX

Version 0.12.0 (2026-11-20)

CareerDossierTeX is an open-source LuaLaTeX toolkit for creating consistent
resumes, cover letters, academic CVs, and statements. One shared profile and
design system keep contact details and formatting the same across documents,
while content stays separate from presentation.

## What it contains

- Four document classes: `careerdossier-resume`, `careerdossier-letter`,
  `careerdossier-cv`, and `careerdossier-statement`, which sets seven types of
  statement.
- Eight shared packages, among them the optional `careerdossier-biblatex`,
  which sets a publication list with BibLaTeX and Biber.
- The manual, with its source, `doc/careerdossier.tex`.
- `templates/`, one structural template per class to copy and fill in.

Output is single-column, and its text can be selected, searched, and extracted.
Tagged PDF is an opt-in preview, with `\DocumentMetadata{tagging=on}`. It is not
a PDF/UA, WCAG, or ATS conformance claim; the manual's section "Tagged
structure" says what has been verified.

## Requirements

LuaLaTeX is the only supported engine: XeLaTeX and pdfLaTeX stop with an
explicit error. The minimum LaTeX kernel is 2024-11-01. The manual lists the
packages and fonts the toolkit loads.

## Getting started

1. Put the `careerdossier-*.sty` and `careerdossier-*.cls` files where LaTeX
   finds them; beside your document is enough. The manual's section "Three ways
   to install" also covers a local `texmf` tree and Overleaf.
2. Copy the template for your document from `templates/` and fill it in.
3. Build it with `latexmk -lualatex <file>.tex`.

## Documentation

- The manual is the complete reference for authors. The CTAN archive holds it
  as `doc/careerdossier.pdf`; in a copy of the repository, `make manual` builds
  it into `build/manual/`.
- `CHANGELOG.md` lists the changes in each release, and the manual's section
  "Upgrading from an earlier release" says what a document needs.
- [Examples](https://github.com/amirhs1/CareerDossierTeX/tree/main/examples):
  complete documents of every class.
- [Contributing](https://github.com/amirhs1/CareerDossierTeX/blob/main/CONTRIBUTING.md):
  how to propose, test, and submit a change, and what the project does not plan
  to support.
- [AI policy](https://github.com/amirhs1/CareerDossierTeX/blob/main/AI-POLICY.md):
  AI tools are used in this project; the policy says how, and how each part is
  checked.

## Maintainer and contact

Copyright (C) 2026 Amir Sadeghi, the current maintainer.

Report a problem or ask a question on the issue tracker:
<https://github.com/amirhs1/CareerDossierTeX/issues>

Report a vulnerability privately, as the
[security policy](https://github.com/amirhs1/CareerDossierTeX/blob/main/SECURITY.md)
says.

Source and development: <https://github.com/amirhs1/CareerDossierTeX>

## License

CareerDossierTeX is distributed under the LaTeX Project Public License, version
1.3c or, at your option, any later version. `LICENSE` holds the full text. The
Work has the LPPL maintenance status `maintained`, and `manifest.txt` lists the
files it consists of.

Documents and PDFs produced with CareerDossierTeX are not required to use the
LPPL merely because they were created with these classes.
