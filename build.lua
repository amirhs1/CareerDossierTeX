-- build.lua — l3build configuration for CareerDossierTeX.
--
-- It configures the module-level regression suite: each `.lvt` source in
-- tests/regression/ is compiled and its filtered log compared against the saved
-- `.tlg` baseline.
--
--   make regression            run the whole regression suite
--   make regression TEST=<name>
--                              run one test (name without the .lvt extension)
--   make update-baselines FIXTURE=<pattern>
--                              regenerate baselines, only for an intended,
--                              reviewed output change (tests/README.md,
--                              "Baselines are load-bearing")
--
-- Every other suite under tests/ is shell-driven and is not invoked by l3build.
--
-- It also configures the CTAN release archive, which `make ctan` builds as
-- careerdossier-ctan.zip. `l3build ctan` runs `check` first and skips the zip
-- stage when it fails. It does not run the shell-driven suites; `make check
-- FULL=1` runs them all, and `MAINTAINING.md`, "Release procedure", requires it
-- before a release.
--
-- Nothing here uploads: only the maintainer publishes a release (`AGENTS.md`,
-- "Git").

module = "careerdossier"

-- Handwritten sources live at the repository root; there is no .dtx/.ins unpack
-- step. Copy the packages and classes into the test sandbox so `\usepackage`
-- and `\documentclass` resolve them.
sourcefiledir = "."
sourcefiles   = { "careerdossier-*.sty", "careerdossier-*.cls" }
installfiles  = { "careerdossier-*.sty", "careerdossier-*.cls" }

-- Regression sources and baselines live under tests/regression/.
testfiledir = "tests/regression"

-- CareerDossierTeX is LuaLaTeX-only.
checkengines = { "luatex" }
stdengine    = "luatex"
checkformat  = "latex"

-- These tests assert token lists and diagnostics, not multi-pass references, so
-- a single compilation per test is enough.
checkruns = 1

-- ---------------------------------------------------------------------------
-- CTAN packaging
-- ---------------------------------------------------------------------------

-- The release the archive publishes, read out of the Work rather than restated:
-- build.lua is not part of the Work, so tests/lint/run-version-declarations.sh
-- would not see a stale literal here. That lint holds every declaration equal,
-- so any Work file would do. A parse failure is an error, so it also fails
-- `make regression`.
local function work_release()
  local path = sourcefiledir .. "/careerdossier-base.sty"
  local source = assert(io.open(path, "r"),
    "build.lua: cannot read " .. path .. " to derive the release version")
  local date, version
  for line in source:lines() do
    -- Skip comments: prose that quotes a declaration must not satisfy the match.
    if not line:match("^%s*%%") then
      local d, v = line:match(
        "\\ProvidesExplPackage%s*{[^{}]*}%s*{%s*([^{}]-)%s*}%s*{%s*([^{}]-)%s*}")
      if d then
        date, version = d, v
        break
      end
    end
  end
  source:close()
  -- The date is not published, because CTAN's upload form has no date field.
  -- Matching the whole { name } { date } { version } triple is what makes the
  -- third group the version.
  assert(version and version ~= "" and date and date ~= "",
    "build.lua: no parseable \\ProvidesExplPackage date and version in " .. path)
  return version
end

local release_version = work_release()

-- CTAN requires one top-level directory named for the package. `careerdossier`
-- was free on CTAN (`MAINTAINING.md`, "Name and filename availability").
ctanpkg    = "careerdossier"

-- The archive's README is its own short file; the repository's README.md does not
-- ship. l3build renames this file to README.md in the archive, because its name
-- does not begin with `README.`.
ctanreadme = "README-CTAN.md"

-- The manual and its source: CTAN requires "PDF documentation together with its
-- source". l3build typesets each `typesetfiles` entry and copies both the source
-- and the PDF into the archive, so `docfiles` is empty on purpose: naming the
-- source there would copy it twice.
docfiledir   = "doc"
typesetfiles = { "careerdossier.tex" }
docfiles     = { }

-- The manual is LuaLaTeX-only, so l3build's pdflatex default cannot build it.
-- Three runs settle the table of contents and hyperref's anchors.
typesetexe  = "lualatex"
typesetopts = "-interaction=nonstopmode -halt-on-error"
typesetruns = 3

-- Files at the top level of the archive. Named explicitly: l3build's default,
-- `{"*.md", "*.txt"}`, would also ship CONTRIBUTING.md, AGENTS.md, CLAUDE.md, and
-- AI-POLICY.md, which address contributors.
--
-- README-CTAN.md carries the license statement and the version identifier CTAN
-- requires. manifest.txt defines the Work, and every source file's license notice
-- points at it.
--
-- `templates` is a directory, which l3build copies whole. A glob such as
-- `templates/*.tex` would flatten its files into the top level. examples/ does
-- not ship.
textfiles = { "README-CTAN.md", "LICENSE", "CHANGELOG.md", "manifest.txt", "templates" }

-- Keep the archive's directory layout the same as the repository's. l3build's
-- default would flatten the manual's source in among the .sty and .cls files.
flatten = false

-- No .tds.zip: TDS packaging is optional, and CTAN's installers derive the tree
-- from the archive (`MAINTAINING.md`, "TDS packaging").
packtdszip = false

-- CTAN upload metadata. Do not run `l3build upload`: only the maintainer
-- publishes, and a CTAN upload cannot be withdrawn.
--
-- `email` is absent deliberately. CTAN requires the uploader's address, so an
-- upload cannot complete by accident from a checkout alone; the maintainer
-- supplies it with `l3build upload --email <address>`.
uploadconfig = {
  pkg      = ctanpkg,
  version  = release_version,
  author   = "Amir Sadeghi",
  uploader = "Amir Sadeghi",
  license  = "lppl1.3c",
  summary  = "A reusable LuaLaTeX toolkit for consistent career documents",
  -- LuaLaTeX-only packages are filed here rather than under macros/latex/contrib,
  -- as ctan.org/pkg/lua-ul is. CTAN staff may still reassign the path on upload.
  ctanPath = "/macros/luatex/latex/careerdossier",
  -- Slugs from ctan.org/topic/cv and /topic/letter.
  topic      = { "cv", "letter", "class" },
  home       = "https://github.com/amirhs1/CareerDossierTeX",
  repository = "https://github.com/amirhs1/CareerDossierTeX",
  bugtracker = "https://github.com/amirhs1/CareerDossierTeX/issues",
  support    = "https://github.com/amirhs1/CareerDossierTeX/issues",
  -- A first upload, not an update. Change this at the first revision.
  update = false,
  description = [[
CareerDossierTeX produces a resume, cover letter, academic CV, and seven types
of academic statement from one shared profile file, so that names, contact
details, links, and visual styling stay consistent across a set of application
documents.

The toolkit is eight packages and four document classes sharing one calibrated
system of type, rhythm, list, and geometry tokens. Output is single-column and
plain-text-extractable by design, the semantic structure is available to
assistive technology through an opt-in tagged-PDF path, and a BibLaTeX/Biber
integration for publication lists is optional.

LuaLaTeX is the only supported engine; other engines stop with an explicit
error.
]],
}
