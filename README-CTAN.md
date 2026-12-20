# CareerDossierTeX

Version 0.12.0 (2026-11-20)

A LuaLaTeX toolkit that typesets a resume, a cover letter, an academic CV, and
seven types of academic statement from one shared profile file, so that names,
contact details, links, and visual styling stay the same across a set of
application documents.

## What it contains

- Four document classes: `careerdossier-resume`, `careerdossier-letter`,
  `careerdossier-cv`, and `careerdossier-statement`.
- Eight shared packages, among them the optional `careerdossier-biblatex`,
  which sets a publication list with BibLaTeX and Biber.
- `doc/careerdossier.pdf`, the manual, with its source `doc/careerdossier.tex`.
- `templates/`, one structural template per class to copy and fill in.

Output is single-column, and its text can be selected, searched, and extracted.
Tagged PDF is available on request with `\DocumentMetadata{tagging=on}`.

## Requirements

LuaLaTeX is the only supported engine: XeLaTeX and pdfLaTeX stop with an
explicit error. The minimum LaTeX kernel is 2024-11-01. The manual lists the
packages and fonts the toolkit loads.

## Getting started

Copy the template for your document from `templates/`, fill in the profile, and
compile it with LuaLaTeX. The manual, `doc/careerdossier.pdf`, is the complete
reference; its section "Upgrading from an earlier release" gives the changes
between releases, and `CHANGELOG.md` lists them release by release.

## Licence

CareerDossierTeX is distributed under the LaTeX Project Public License,
version 1.3c or, at your option, any later version. `LICENSE` holds the full
text. The Work has the LPPL maintenance status `maintained`, and `manifest.txt`
lists the files it consists of.

Documents and PDFs produced with CareerDossierTeX are not required to use the
LPPL merely because they were created with these classes.

## Maintainer and contact

Copyright (C) 2026 Amir Sadeghi, the current maintainer.

Report a problem or ask a question on the issue tracker:
<https://github.com/amirhs1/CareerDossierTeX/issues>

Source and development: <https://github.com/amirhs1/CareerDossierTeX>
