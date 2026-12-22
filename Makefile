# Makefile — CareerDossierTeX
#
# Build and test commands live here so local workflows and CI can invoke the
# same entry points. When a command is wired into CI, keep both places aligned.
#
# Requirements: LuaLaTeX and latexmk for everything except `lint`, which
# compiles nothing. Its scripts need bash, awk, make, and git; the
# accented-spellings lint also needs perl, the harness lint shellcheck, and the
# archive lint zip and unzip. A lint whose tool is missing fails rather than
# skips.
#
# Beyond that: l3build for `regression`; texlua for `ctan-lint`; pdftotext
# (Poppler) for `layout`, `extract-test`, `bibliography-test`, `links`, and
# `tagging`; pdftoppm (Poppler) for `review-page-two`; BibLaTeX and Biber for
# `bibliography-test`, `links`, and `academic-bibliography`. `links` skips its
# bibliography fixtures with a notice when Biber is absent.
#
# `tagging` also uses veraPDF, mutool, Biber, and, on macOS, PDFKit through
# osascript. Each of those gates skips with a notice when its tool is absent,
# and the runner reports which did not run, so a local pass does not by itself
# mean that every gate was exercised.
#
# Scoping a suite while developing. With no selector, each runs in full:
#
#   make regression TEST=base-diagnostics     one l3build test, by exact name
#   make smoke      FIXTURE=bad-muted         every fixture matching the pattern
#   make layout     FIXTURE='resume-*'        pattern anchored at the start
#   make extract-test FIXTURE=statement
#   make tagging    FIXTURE=cv-subsection     one tagged-PDF fixture group
#
# `TEST` goes to `l3build check <name>`, which takes an exact name. `FIXTURE` is
# a shell glob matched anywhere in a fixture's basename, and a pattern that
# matches nothing fails the run. `tests/<suite>/run.sh --list` prints the names.
# `tagging` selects by group, because a group's `-untagged` and `-ua2` companions
# are checked against its base fixture.
#
# `check` and `check-serial` run every suite unfiltered, whatever TEST and
# FIXTURE hold.
#
# Running the full suite. CI's required checks are the gate (`AGENTS.md`,
# "Commands"); `check` is the optional local run:
#
#   make check                  every suite, four targets at a time, or only
#                               the lints on a docs-only change
#   make check FULL=1           every target, whatever the change touches
#   make check JOBS=2           the same targets, two at a time
#   make check-serial           one target after another, deterministic,
#                               never scoped
#
# JOBS defaults to 4: 211 s against 439 s serial, on a machine with four cores.
# JOBS=8 ran in 162-186 s there. It is unmeasured on a machine with more cores,
# not barred.
#
# The driver is tests/check-parallel.sh. It is not `make -j`, because the GNU
# make 3.81 that macOS ships has no `--output-sync`, and interleaved output does
# not say which suite failed.
#
# Fanning out inside a suite. `smoke`, `layout`, and `tagging` also take JOBS=N,
# which runs N of their fixtures at once, through tests/lib/fanout.sh:
#
#   make layout JOBS=8 FIXTURE='resume-*'
#
# The two layers multiply, so `check` pins the inner one to 1: a command-line
# JOBS lands in MAKEFLAGS, and every sub-make would otherwise inherit it. Raise
# it deliberately:
#
#   make check JOBS=4 INNER_JOBS=2             process budget 4 x 2 = 8
#
# Run `make help` for the target list.

BUILD_DIR        := build
EXAMPLES_BUILD_DIR := $(BUILD_DIR)/examples
MANUAL_BUILD_DIR := $(BUILD_DIR)/manual
# -g makes latexmk rebuild even when it judges the PDF up to date: without it, a
# package touched since the last build leaves that build's PDF in place.
LATEXMK       := latexmk -g -lualatex -interaction=nonstopmode -halt-on-error \
                 -output-directory=$(EXAMPLES_BUILD_DIR)
MANUAL_LATEXMK := latexmk -lualatex -interaction=nonstopmode -halt-on-error \
                 -output-directory=$(MANUAL_BUILD_DIR)
MANUAL        := doc/careerdossier.tex
RESUME        := examples/industry/resume-english.tex
LETTER        := examples/industry/letter-industry.tex
ACADEMIC_CV   := examples/academic/cv-academic.tex
ACADEMIC_BIBLIOGRAPHY := examples/academic/cv-bibliography.tex
ACADEMIC_LETTER := examples/academic/letter-academic.tex
STATEMENTS := examples/statements/research-statement.tex \
              examples/statements/teaching-statement.tex \
              examples/statements/teaching-philosophy-statement.tex \
              examples/statements/diversity-statement.tex \
              examples/statements/artist-statement.tex \
              examples/statements/statement-of-purpose.tex

# `make` with no target builds every supported example.
.DEFAULT_GOAL := examples

.PHONY: help examples resume letter academic-cv academic-bibliography academic-letter statements manual ctan check check-serial check-targets check-docs-only-targets test lint ctan-lint regression smoke layout review-page-two review-matrix review-entrymeta-muted review-link-decoration review-linebreak review-linebreak-parallel review-pagefill review-spacing extract-test update-baselines bibliography-test example-test links metadata annotations tagging clean

help: ## List the available targets
	@printf 'CareerDossierTeX make targets:\n\n'
	@grep -E '^[a-z][a-zA-Z_-]*:.*## ' $(MAKEFILE_LIST) \
	  | sed -E 's/^([a-zA-Z_-]+):.*## (.*)/\1|\2/' \
	  | awk -F'|' '{printf "  %-26s %s\n", $$1, $$2}'
	@printf '\n'

examples: resume letter academic-cv academic-bibliography academic-letter statements ## Build every supported example (default)

$(EXAMPLES_BUILD_DIR):
	@mkdir -p $(EXAMPLES_BUILD_DIR)

resume: | $(EXAMPLES_BUILD_DIR) ## Build the resume example
	$(LATEXMK) $(RESUME)

letter: | $(EXAMPLES_BUILD_DIR) ## Build the cover-letter example
	$(LATEXMK) $(LETTER)

academic-cv: | $(EXAMPLES_BUILD_DIR) ## Build the academic CV example
	$(LATEXMK) $(ACADEMIC_CV)

academic-bibliography: | $(EXAMPLES_BUILD_DIR) ## Build the optional BibLaTeX/Biber CV example
	$(LATEXMK) $(ACADEMIC_BIBLIOGRAPHY)

academic-letter: | $(EXAMPLES_BUILD_DIR) ## Build the academic letter example
	$(LATEXMK) $(ACADEMIC_LETTER)

statements: | $(EXAMPLES_BUILD_DIR) ## Build all six statement examples
	$(LATEXMK) $(STATEMENTS)

$(MANUAL_BUILD_DIR):
	@mkdir -p $(MANUAL_BUILD_DIR)

# The PDF manual CTAN requires. The PDF is a build artifact and is not tracked;
# `l3build ctan` puts it in the release archive.
manual: | $(MANUAL_BUILD_DIR) ## Build the PDF manual into build/manual/
	$(MANUAL_LATEXMK) $(MANUAL)

# The CTAN release archive, configured in build.lua and checked against CTAN's
# file rules once built. It is not part of `check`, because it runs the
# regression suite and typesets the manual itself; `ctan-lint` checks the
# configuration without building anything.
#
# Two artifacts land outside $(BUILD_DIR) because l3build puts them there:
# careerdossier-ctan.zip and doc/careerdossier.pdf. `clean` removes both, through
# `l3build clean`.
ctan: ## Build the CTAN release archive and check it against CTAN's file rules; runs l3build check first
	l3build ctan
	tests/lint/run-ctan-archive.sh

# The suite list, in the order both entry points run it: the only copy, so the
# two cannot drift apart. `lint` runs first because it takes seconds and catches
# source-level omissions that every suite below would report as green.
CHECK_TARGETS := lint ctan-lint regression extract-test smoke layout \
                 bibliography-test links metadata annotations tagging example-test

# What `check` dispatches on a docs-only change, which tests/lib/docs-only.sh
# defines for this and for CI's `changes` job alike.
#
# A target joins this list only if it compiles no LaTeX and runs no biber: a
# scoped run skips the driver's font-cache and biber proofs. Each member must
# also be in CHECK_TARGETS, in the same order.
DOCS_ONLY_TARGETS := lint ctan-lint

check: ## The full local run: every suite, or only the lints on a docs-only change; FULL=1 runs all, JOBS=N sets the workers
	tests/check-parallel.sh $(if $(JOBS),--jobs $(JOBS)) \
	  $(if $(INNER_JOBS),--inner-jobs $(INNER_JOBS)) \
	  $(if $(FULL),--full=$(FULL))

# The deterministic path: it removes scheduling as a variable when a parallel run
# reports something surprising. It is never scoped to a docs-only change.
check-serial: $(CHECK_TARGETS) ## check's targets one after another, deterministic
	@printf '\nAll suites passed.\n'

# Never filtered. A target-specific value reaches every prerequisite, and
# `override` lets it outrank a FIXTURE or TEST on the command line as well as
# one left in the environment. The parallel path empties the same two in
# tests/check-parallel.sh.
check-serial: override FIXTURE :=
check-serial: override TEST :=

# Not in `help`: it lets the driver read the list make expands instead of a copy.
check-targets:
	@printf '%s\n' $(CHECK_TARGETS)

# Likewise, for the docs-only subset the driver narrows to.
check-docs-only-targets:
	@printf '%s\n' $(DOCS_ONLY_TARGETS)

test: check ## Alias for check

# The lints `make lint` runs, in this order. `lint` runs every one, even after a
# red one, then names each red one and fails. Each entry is one command; no path
# here holds a space, so the shell splits the list into entries, and an entry
# with an argument is quoted to stay whole. tests/lint/run-runner-listing.sh
# fails when a lint runner is missing from every target `check` runs.
LINTS := tests/lint/run.sh \
         tests/lint/run-version-declarations.sh \
         tests/lint/run-fixture-filter.sh \
         tests/lint/run-fixture-headers.sh \
         tests/lint/run-markdown-anchors.sh \
         tests/lint/run-prose-pointers.sh \
         tests/lint/run-agents-layout.sh \
         tests/lint/run-section-sign.sh \
         tests/lint/run-texlive-digest.sh \
         tests/lint/run-testphase-keys.sh \
         tests/lint/run-module-graph.sh \
         tests/lint/run-accented-spellings.sh \
         tests/lint/run-manual-names.sh \
         tests/lint/run-name-coverage.sh \
         tests/lint/run-manual-examples.sh \
         tests/lint/run-token-values.sh \
         tests/lint/run-text-guards.sh \
         tests/lint/run-runner-helpers.sh \
         tests/lint/run-update-baselines.sh \
         tests/lint/run-assertion-tables.sh \
         tests/lint/run-list-remnant.sh \
         tests/lint/run-smoke-verdicts.sh \
         tests/lint/run-commit-msg-hook.sh \
         tests/lint/run-docs-only.sh \
         'tests/lint/run-ctan-archive.sh --self-test' \
         tests/lint/run-shellcheck.sh \
         tests/lint/run-runner-listing.sh \
         'tests/check-parallel.sh --self-test'

lint: ## Every static check over the sources, the documentation, and the harness; LINTS in the Makefile lists them
	@red=; \
	for lint in $(LINTS); do \
	  printf '%s\n' "$$lint"; \
	  $$lint || red="$$red|$$lint"; \
	done; \
	if [ -n "$$red" ]; then \
	  printf '\nRed lints:\n'; \
	  printf '%s\n' "$${red#|}" | tr '|' '\n' | sed 's/^/  /'; \
	  exit 1; \
	fi

regression: ## Module regression suite (l3build check); TEST=<name> runs one test
	l3build check $(TEST)

# Not part of `lint`, which CI runs on a bare runner without TeX. This one loads
# build.lua under `texlua` to read the version l3build would publish. In CI it is
# a step of the `regression` job.
ctan-lint: ## Check build.lua's CTAN packaging configuration (needs texlua)
	tests/lint/run-ctan-config.sh

smoke: ## Supported builds and required failures; FIXTURE=<pattern> scopes it, JOBS=N fans out
	tests/smoke/run.sh $(if $(JOBS),--jobs $(JOBS)) "$(FIXTURE)"

layout: ## Layout-stress fixtures; FIXTURE=<pattern> scopes it, JOBS=N fans out
	tests/layout/run.sh $(if $(JOBS),--jobs $(JOBS)) "$(FIXTURE)"

review-page-two: ## Render five-family and all statement page-two reviews
	tests/layout/render-page-two.sh

review-matrix: ## Render the normal/narrow x 10/11/12pt reference matrix (#147)
	tests/layout/render-size-margin-matrix.sh

review-entrymeta-muted: ## Render the column/inline/leader x italic/gray/both/plain matrix (#230, #324, #678)
	tests/layout/render-entrymeta-muted-matrix.sh

review-link-decoration: ## Render the print/screen link-decoration pair (#278)
	tests/layout/render-link-decoration.sh

review-linebreak: ## Sweep a line-breaking parameter over both corpora (#316)
	tests/layout/sweep-linebreak.sh $(SWEEP_ARGS)

review-linebreak-parallel: ## review-linebreak with one sweep per value in parallel (#316)
	tests/layout/sweep-linebreak-parallel.sh $(SWEEP_ARGS)

review-pagefill: ## Report page fill and the atom forcing each break (#334)
	tests/layout/report-pagefill.sh

# Two runners, deliberately. report.sh measures \vbox fixtures and so names
# every boundary by construction; report-pages.sh walks a real shipped page and
# so reaches the identity stack and the letterhead, which no \vbox can hold, but
# can only name a boundary by the text on either side. Where both reach the same
# gap they must agree, which is the cross-check between them.
review-spacing: ## Report the structural and visible gap at every boundary (#417)
	tests/spacing/report.sh
	tests/spacing/report-pages.sh

extract-test: ## Extraction round-trip vs baselines; FIXTURE=<pattern> scopes it
	tests/extraction/run.sh "$(FIXTURE)"

# Never part of `check`: it rewrites committed files. FIXTURE is required, and
# FIXTURE='*' selects everything.
update-baselines: ## Regenerate the baselines FIXTURE=<pattern> selects, and name those this platform cannot
	tests/update-baselines.sh "$(FIXTURE)"

# Builds every example but the two profiles, and every template, and checks
# properties that hold for any content, never a baseline. blocks.sh then deletes
# each block a template marks Required or Optional and checks what the comment
# says.
example-test: ## Build every example and template by property, and delete each template block
	tests/examples/run.sh
	tests/examples/blocks.sh

bibliography-test: ## Biber sorting and identifier-precedence fixture
	tests/bibliography/run.sh

links: ## Copy-paste integrity of URLs and e-mail addresses
	tests/links/run.sh

metadata: ## Default-path PDF metadata (/Lang), and /Title and /Author across both paths
	tests/metadata/run.sh

annotations: ## Link-annotation action types (/S/URI, never /S/GoToR)
	tests/annotations/run.sh

tagging: ## Opt-in tagged-PDF structure fixtures; FIXTURE=<pattern> scopes it, JOBS=N fans out
	tests/tagging/run.sh $(if $(JOBS),--jobs $(JOBS)) "$(FIXTURE)"

clean: ## Remove generated documents, logs, and the l3build sandbox
	-@l3build clean >/dev/null 2>&1
	@rm -rf $(BUILD_DIR)
	@rm -rf tests/tagging/reports
	@printf 'Cleaned generated files. Tracked source and .tlg baselines are untouched.\n'
