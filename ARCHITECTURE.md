# CareerDossierTeX Architecture

For people changing the code: which module owns which concern, why the
boundaries fall where they do, and how the pieces load. It is the reference for
deciding *where* a change belongs. What each public name does belongs in
the PDF manual, [`doc/careerdossier.tex`](doc/careerdossier.tex); which
release a change belongs to, in its issue's milestone; and what
a release has to satisfy before it ships, in `MAINTAINING.md`, "Release
checklist". This file restates none of them.

## What this file enforces

The separation of concerns itself — profile data, rendered components,
calibrated tokens, typography, theme, page layout — is the module graph below,
and `README.md` states what the toolkit is for. Four rules are this document's
own, and each one decides where a change belongs:

1. A class owns page-level behavior and nothing else. Geometry, type, color,
   and rendered parts belong to the package that owns them.
2. An option is validated once, by the package that owns the behavior, not by
   each class that accepts it.
3. Missing optional fields must be safe: collect the present fields, then insert
   separators, so an absent value leaves nothing behind.
4. Do not create empty placeholder classes or modules for a future release;
   `manifest.txt` is the complete list of what exists.

## Module graph and data flow

All four classes load the same three shared packages, and no shared package
knows which class loaded it. `careerdossier-components.sty` loads four more, so a
class reaches them without naming them:

```text
careerdossier-{resume,letter,cv,statement}.cls
        │
        ├── careerdossier-tokens.sty       size and spacing
        ├── careerdossier-components.sty   rendered parts
        │       ├── careerdossier-typography.sty  engine guard, fonts, text roles
        │       ├── careerdossier-theme.sty       color
        │       ├── careerdossier-links.sty       links and linked fields
        │       └── careerdossier-metadata.sty    derived PDF metadata
        └── careerdossier-base.sty         profile state and validation

careerdossier-biblatex.sty  ──optional──▶  biblatex / Biber
```

Loading order may differ where an implementation requires it; the direction may
not. `make lint` checks it (`tests/README.md`, "Module-graph lint"): a module
loads only modules above it in this tree, and no Work file loads
`careerdossier-biblatex.sty` or `biblatex`. No shared package depends on a
class. `careerdossier-biblatex.sty` is the one optional edge, and
`careerdossier-cv.cls` must not load it or `biblatex` —
that separation is what makes the no-BibLaTeX CV path supportable. A CV document
may load the integration package itself, but neither it nor the external
toolchain becomes a dependency of the shared profile or of any other class.

Values flow the other way. A profile enters once and every option is validated
by the package that owns the behavior, not by the class that accepted it:

```text
profile file ──▶ \CDossierSetup ──▶ careerdossier-base.sty
                                        ├── validation
                                        ├── field lookup
                                        └── presence tests
                                                │
                                                ▼
                                    careerdossier-components.sty
                                        renders identity, contact line, entry
                                        primitives, furniture, section rules,
                                        list breaks; links and PDF metadata
                                        through two of the packages it loads
                                                │
                                                ▼
document class ── chooses paper, owns structure and the running label
    │
    ├── fontsize, margin        ─────▶ tokens       type scale, rhythm, geometry
    ├── bodyfont                ─────▶ typography   engine guard, fonts, roles
    ├── medium, muted, entrymeta ────▶ components   furniture, de-emphasis,
    │                                               entry-metadata placement
    └── color and rule tokens  ─────▶ theme
            │
            ▼
        PDF output
```

The class is not where geometry lives. It hands each option to its owner with
`\PassOptionsToPackage` before `\LoadClass`, so a value is validated once
rather than separately in four classes.

Nor does a class write out the options it shares with the others. Every class
takes `fontsize`, `margin`, `paper`, `bodyfont`, `medium`, and `muted`, and the
resume and CV also take `entrymeta`; `careerdossier-base.sty` declares them,
and each class calls its generators with its own module name and key path
(#266). See `careerdossier-base.sty` below.

The one option a class also accepts inside the document is `entrymeta`, as a
key in `\CDossierSection`'s optional argument on the resume and CV (#569). The
class owns the key and its `unknown-section-key` error, and hands the value to
`careerdossier-components.sty`, which validates it against the same
declaration its package option uses and restores the document's value at every
section, so a value never outlives the section that set it.

## File responsibilities

### `careerdossier-tokens.sty`

Owns the shared, calibrated design scale.

Responsibilities:

- resolve `fontsize=10pt|11pt|12pt` into the body size and complete type scale;
- derive structural vertical rhythm from the body baseline;
- own rule thickness and flush-left list metrics;
- resolve `margin=normal|narrow` to one-inch or half-inch margins; and
- provide the only shared body-size and `geometry` application primitives.

It must not own colors, font files, semantic typography roles, rendered
components, document metadata, or paper selection. The document classes choose
their defaults and paper size, then pass those inputs into this package.

#### Ownership boundary

Three packages are easy to confuse because all three are described as owning
"tokens". They are separated by the question each one answers:

| Package | Answers | Owns | Does not own |
|---|---|---|---|
| `careerdossier-tokens` | *How big, and how far apart?* | body size, type scale, vertical rhythm, rule thickness, list metrics, margin presets | any color, any font file, any named text role |
| `careerdossier-typography` | *In which typeface and role?* | engine guard, font loading, semantic roles such as name, section, entry title, and body | the point sizes and gaps those roles are set at, and any color — which is why the de-emphasis role is component-owned |
| `careerdossier-theme` | *In which color?* | semantic monochrome color, rule color, link color | every dimension |

A semantic role therefore asks `careerdossier-tokens` for its size and asks
`careerdossier-theme` for its color; neither of those packages knows the role
exists.

#### Dependency direction

`careerdossier-tokens` sits at the bottom of the project's own graph. It
requires only `l3keys2e` and `geometry` and loads no other CareerDossierTeX
module, so nothing it owns can depend on fonts, color, validation, or rendered
output. `careerdossier-components` and all four document classes require it.
The direction is one-way: the tokens package never learns which class loaded
it.

The one-way direction extends to how options arrive. Like
`careerdossier-typography` and `careerdossier-components`, this package uses
`\ProcessKeysPackageOptions`, which reads local package options only and never
the global `\documentclass` list. `fontsize` and `margin` are public *class*
options: each class validates its own value and forwards the resolved one with
`\PassOptionsToPackage`, so a value reaches this package only after the class
that owns the public surface has accepted it. Reading the global list here
would make this package re-validate the raw class option on its own account and
report a rejected value a second time, under a package name that appears in no
`\usepackage` line the class user wrote (#232). A direct `\usepackage` user
still gets the full validation contract through the package's own option list.

#### Type scale

Each step's size and leading at each `fontsize` are in the manual,
`doc/careerdossier.tex`, "Type scale".

Body leading keeps `article`'s own values so pagination stays predictable.
`article`'s `11pt` option actually sets 10.95 pt, so
`\__cdossier_tokens_apply_body_size:` re-pins `\normalsize` to a whole 11 pt
while leaving the class option honored for leading and display skips.

#### Vertical rhythm

Each spacing token's ratio, and the points it resolves to at each `fontsize`,
are in the manual, `doc/careerdossier.tex`, "Vertical rhythm".

Two ordering relations bind a retune, and neither can be stated at a single
declaration because each relates one token to another:

- The heading-to-rule gap must stay unambiguously smaller than the
  rule-to-content gap — `\CDossierRecordSectionRuleGapSkip` against
  `\CDossierRecordSectionBelowSkip`, currently 1:2.2. At 1:2 the rule starts
  to read as a divider floating between two blocks rather than as part of the
  heading above it. A retune may move both numbers, but not their order.
- Both list-edge ratios stay below `\CDossierRecordSectionBelowSkip` (#191,
  #206), or entering a list would look like entering a section.

`tests/regression/tokens-invariants.lvt` asserts both relations at 10, 11, and
12 pt. From `v0.7.0` until #420, `\CDossierRecordListEdgeBelowSkip` (0.50)
exceeded `\CDossierRecordSectionBelowSkip` (0.4375), and nothing asserted the
second relation.

Every other constraint on these values is commented at the declaration it
governs in `careerdossier-tokens.sty`, which is also where the measurement
behind it lives: the rule gap's hard lower bound, the heading's own depth
(#169); why the four `Prose…` tokens own the complete gap including the
`\parskip` an adjacent paragraph contributes, and must stay above
`\CDossierProseParSkip` (#177); and the `0.25` floor on the list opening edge,
which Poppler's reading order imposes rather than this design (#219, #230).

The tagged path reaches the same closing edge by a different route (#193):
LaTeX Lab's block templates leave `\@topsepadd` at 0 pt, so
`careerdossier-components.sty` opens a tagged record list through one function,
`\__cdossier_components_tagged_list_begin:nn`, that sets LaTeX Lab's own
opening and closing keys from the two record-list tokens instead (#852).
"Testphase interfaces stay behind one wrapper", below, states the rule that
keeps those keys there.

##### Record and prose section headings render alike

The rule under a record section heading is part of the heading (#420; the
maintainer decided on 2026-08-15 that the two kinds of section heading render
alike, and on 2026-11-06 which reading of "alike" applies). A record heading
therefore ends at its rule, and the gap compared with a prose section is the
white from the rule to the body against the white from a prose heading to the
text below it. The white above is the same for both, because both are
body-to-heading with the same token and heading size.

The two below-gaps are built differently, so they are compared as a band
rather than as two numbers. A rule takes no interline glue, so the record white
is `\CDossierRecordSectionBelowSkip` alone, whatever the heading's glyphs. The
prose white includes interline glue, `baselineskip - depth(heading) -
height(next)`, so a heading with descenders gets less of it. Measured with
`make review-spacing` on the same two heading texts in both fixtures, in
points, ink to ink:

| | 10 pt | 11 pt | 12 pt |
|---|---:|---:|---:|
| White above, both kinds | 13.12 | 14.56 | 15.39 |
| Prose below, heading with a descender (`Experience`) | 7.27 | 8.57 | 8.91 |
| Prose below, heading without (`Research Vision`) | 9.57 | 11.08 | 11.62 |
| Record rule to body | 8.25 | 9.35 | 9.97 |
| Record minus the band's midpoint | -0.17 | -0.47 | -0.30 |

The tolerance is that the record white lies inside the prose band and within
one grid step (1/16 of the body baseline: 0.75 / 0.85 / 0.91 pt) of its
midpoint, at every size. The report prints this comparison as
`build/spacing/section-alike.tsv`. Two grid values meet it: 0.6875 and 0.75.
0.6875 is closer at 10 and 12 pt, 0.75 at 11 pt (0.38 against 0.47 pt), and
0.6875 has the smaller total error and spends less space. 0.625 misses by more
than a step at 11 and 12 pt.

Two other readings were measured and set aside. Matching the heading-to-rule
clearance would need a rule gap of 0.8125, which puts the rule closer to the
body than to its heading and breaks the first relation above. Treating the rule
as an object inside the gap compares the span from heading to body across the
rule. That span was already within 0.27–0.55 pt of prose, but it reads as
alike only if the rule belongs to neither block, and the rule sits 1.4–4.4 pt
under its heading.

The record section pair is consequently not held to the `above >= 2 x below`
floor that the other heading pairs meet; `tokens-invariants.lvt` explains why.

#### Testphase interfaces stay behind one wrapper

An unstable LaTeX Lab *testphase* interface is reached only through a
CDossier-owned wrapper in `careerdossier-components.sty` (#478). The closing
edge above is the worked case. LaTeX Lab's block-template vertical-space keys
appear there and nowhere else, inside the one function the classes call to open
a tagged record list. If a later LaTeX Lab renames or withdraws one of them, a
tagged build stops at an unknown-key error; the weekly
`texlive-latest-scheduled` workflow is meant to show that before a TeX Live
update reaches the pinned image. One file changes when the interface does, not
every class.

Until #852 a `\SetEnumitemKey` key stood in for the closing keys, behind a guard
that kept a tagged build going without them. The guard looked the keys up in
l3keys, and LaTeX's template code stopped storing them there, so it reported
them missing while they were offered; a guard that cannot see the interface it
guards is worse than a loud failure, which is why it was not replaced.

The rule names a tier, not every tagging call. The tagpdf expl3 API
(`\tag_if_active:TF`, `\tag_struct_begin:n`, `\tag_mc_begin:n`, and the rest of
`\tag_…`) is documented and stable, so it is called directly and not wrapped.
Today `careerdossier-typography.sty`, `careerdossier-components.sty`,
`careerdossier-cv.cls`, and `careerdossier-statement.cls` call it. Putting an
indirection in front of a stable interface would cost a layer and buy nothing.

`tests/lint/run-testphase-keys.sh` enforces the first half: no Work file but
`careerdossier-components.sty` names a LaTeX Lab block-template vertical-space
key, in code or in a comment. `tests/README.md`, "Testphase key lint", lists
the keys and the controls.

#### Boundary ownership

The manual's "Vertical rhythm" table gives each token a value; this section
decides which token a reader actually *sees*. That is a consequence of how a
gap is contributed, not of any token's value, and it is why every boundary has
exactly one owning token.

1. **Blocks compose with `\addvspace`, which takes the maximum and never the
   sum** (#168). Where two tokens meet at one boundary only the larger renders;
   the smaller is unreachable, and changing it produces neither a movement nor a
   diagnostic. #204 therefore gave every boundary one owning token and retired
   the two that could never win a maximum. A gap that must *not* participate in
   a maximum has to be a `\vspace`, and one that must has to be an
   `\addvspace` — `\CDossierRecordEntryGapSkip` was moved between the two for
   exactly that reason.
2. **A paragraph boundary also contributes `\parskip`, and `\addvspace` cannot
   absorb it.** `\parskip` is inserted at the *next* paragraph's start, after
   `\addvspace` has read `\lastskip`, so the two always add. A token at such a
   boundary is emitted as `\addvspace{token − \parskip}`, which is what makes
   the tabulated numbers the gaps a reader measures. The statement class does this
   for its headings; the shared header stack does it for every header line and,
   since #419, for the boundary below the stack.

Two consequences are worth stating because they look like omissions. A token
that cannot move the page is not a token — `\CDossierSharedHeaderParSkip` and
`\CDossierSharedHeaderAboveSkip` were both retired in #220 for that reason, one
because it canceled itself and one because TeX discards glue at the top of a
page. And a token is not always read at the boundary it names: the three
`…ParSkip` tokens are copied into `\parskip` when the class loads, so they
govern every paragraph in the document rather than one gap.

Why a shared token was split rather than kept — `\CDossierProseParSkip` from
`\CDossierLetterParSkip` (#222), and the three header below-skips from one
shared token (#223) — is commented in short where `careerdossier-tokens.sty`
sets each value. The rule behind all of them is the same: a token shared by two
families makes retuning either one a side effect on the other.

#### Dimensions outside the vertical rhythm

The four derived metrics, their derivations, and `\CDossierPageMargin` are in
the manual, `doc/careerdossier.tex`, "Dimensions outside the vertical rhythm".

`\CDossierEmergencyStretch` is the project's single `\emergencystretch` policy,
applied unconditionally by all four classes (#272). It derives from the body
size, not the leading, because emergency stretch is spent on a line's interword
glue: a horizontal quantity takes the horizontal unit of the type scale. A
measure-derived alternative was measured and rejected (#310, which holds the
sweep) — the two are indistinguishable at matched magnitudes, so neither wins on
rescue efficacy, and a measure-derived token would be the only entry in that
table not on the type scale. Raising the ratio is not free: paragraphs that
already set in the third pass get re-broken, so a rescue bought for a stress
fixture is paid for by reflowing documents that were fine.

#### Page-furniture placement

The running header and folio are the only components placed by page geometry
rather than by the vertical rhythm, so `careerdossier-tokens` derives
`headheight`, `headsep`, and `footskip` from the resolved margin and the
furniture line height. The derivation, and why both keys resolve to a baseline
rather than a box edge, is commented at
`\__cdossier_tokens_apply_geometry:n` (#183).

#### Measure, and why the prose classes default to 12 pt

The type scale sets size; the margin preset sets measure. The two interact, so
the per-class defaults are chosen from measured line length rather than from a
single project-wide preference.

Measured in TeX Gyre Termes on US Letter, counting characters including spaces
on full lines of running prose:

| `fontsize` | `margin` | `\textwidth` | Characters per line |
|---|---|---:|---|
| `10pt` | `normal` | 6.5 in | 110–120 (mean ≈ 116) |
| `10pt` | `narrow` | 7.5 in | 130–140 (mean ≈ 136) |
| `11pt` | `normal` | 6.5 in | 102–113 (mean ≈ 106) |
| `11pt` | `narrow` | 7.5 in | 118–127 (mean ≈ 122) |
| `12pt` | `normal` | 6.5 in | 93–101 (mean ≈ 97) |
| `12pt` | `narrow` | 7.5 in | 108–117 (mean ≈ 113) |

The ranges come from two prose samples typeset at each combination and counted
from extracted text, so they are a measured band rather than a constant.

The letter, statement, and CV therefore default to `12pt` at `margin=normal`,
and **must not be quietly moved back to `11pt`**: 12 pt is the only body size
whose full-measure paragraph at a one-inch margin lands near the 45–90
characters Butterick gives, and within sight of Bringhurst's 45–75. At 11 pt the
same margin yields about 106. Capping `\textwidth` from a target measure
instead was rejected for this release: reaching roughly 80 characters at 11 pt
needs side margins near 1.68 in, which no career-services guidance endorses.

The resume is the deliberate exception — `11pt` at `margin=narrow`, the longest
measure in the project — because one-page capacity was judged worth more than
the measure. The trade is bounded, since `\hfill`-split entry lines and short
bullets never approach the full measure, but it is real in a full-width summary
paragraph. Do not narrow the resume's default without revisiting the capacity
argument: it is an accepted limitation, not an oversight.

#### Page-break penalties

`careerdossier-tokens.sty` owns the named typographic penalties (#171), which
`\CDossierApplyPageBreakPenalties` applies, and the resume/CV-only structural
keep-together penalties (#145), which the components and the two record classes
read where they are used. All but `\CDossierListInteriorPenalty` (`9997`, so an
over-long list can still break) default to `10000`, which `\raggedbottom` is
what makes safe — and that `\raggedbottom` is inherited from `article.cls`
rather than set here, which is why the `tokens-*-defaults` baselines assert each
class's bottom-fill state (#335). Two routes away from that default were
measured and declined. Any lower penalty lets a line be stranded, whatever its
value, because page badness is constant, as the comment beside the declarations
says (#342). A stretchable `\topskip` is the other route, and the last paragraph
of this section says why it was declined (#351).

One structural keep lives outside this module, in `careerdossier-letter.cls`:
the `\nobreak` between closing text and signature name (#421), which the club
and widow parameters cannot reach because it is two one-line paragraphs rather
than one paragraph's edges.

LaTeX's `\raggedbottom` leaves `\topskip` rigid and puts its stretch in the
output routine, where the page builder never sees it. Plain TeX's puts the
stretch in `\topskip`, where the builder does. Making `\topskip` stretchable
would therefore let the builder trade a stranded line for a fuller page, and
would also make LaTeX's `-300` `\@secpenalty` take effect, which moves breaks
earlier. It would price the no-stranded-line guarantee instead of keeping it.

#### Hyphenation

`\hyphenpenalty` and `\exhyphenpenalty` are deliberately left at TeX's default
of `50` with no token (#309), and the `tokens-*-defaults` baselines record both
so a later change argues with a diff. A comment in `careerdossier-tokens.sty`,
above the page-break penalties, gives the reason in short: a higher value trades
each hyphen it removes for a loose line, and forbidding hyphenation outright
produces overfull boxes. The measurements are in #309, for the pair, and #542,
for each penalty alone; `make review-linebreak` repeats them (#316).

### `careerdossier-base.sty`

Shared profile state and validation: the project's data model, not its page. The
file's own header comment states the responsibilities and what it must not
define.

It is also where shared class options are declared (#266). One internal
generator, `\__cdossier_base_declare_shared_options:nn`, declares the six
options every class takes; a second, `\__cdossier_base_declare_record_options:nn`,
declares `entrymeta` for the two record classes only, on the same Record versus
Prose line as the `\CDossierRecord…Skip` and `\CDossierProse…Skip` token
families. Each class loads `careerdossier-base.sty` before it processes its
options and calls them with its own module name and key path, so the error text
still names the class. For each option a generator emits the class's storage
variable, its `unknown-<key>` message, and its key properties, and sets the
default wherever every class agrees on it. The class keeps everything that
differs: its `fontsize` and `margin` defaults, its own options (`family`,
`type`, `numbering`), its `unknown-option` message, and the forwarding.

The owning packages keep their own declarations, so each package still
validates what it receives. Those package options are internal: a document sets
them through its class, as the manual states. A value list therefore
lives in two places, the generator and the owning package, and the option lint
compares them (`tests/README.md`, "Option lint"). `paper` has no owning
package: the generator is its only declaration.

The record structure the two record classes share follows the same pattern
(#730). `\__cdossier_components_declare_record_structure:nnn` in
`careerdossier-components.sty` defines `\CDossierSection`,
`\CDossierSubsection`, `CDossierEntry`, and `CDossierItemize` once, and each
record class calls it once with its message module, its key-path prefix
(`cdossier` for the resume, `cdossier / cv` for the CV), and the help text of
a missing entry title. The key paths differ because each is printed in an
error message the regression baselines pin.

### English strings and the absence of a language module

CareerDossierTeX is English-only and has no language-abstraction module and no
`\CDossierLabel` command. This is a settled design decision, not a gap: Farsi,
bilingual, and RTL support is dropped (see `CONTRIBUTING.md`, "Standing
non-goals"), and a label indirection layer earns its keep only once a second
language exists.

The letter's English defaults (`Dear Hiring Manager,` and `Sincerely,`) are
therefore defined inline in `careerdossier-letter.cls`, which owns letter
prose structure. They are defaults, not fixed strings — `\CDossierLetterSetup`
exposes `salutation` and `closing` keys, so a user overrides them per document
without any language machinery:

```latex
\CDossierLetterSetup{
  salutation = {Dear Dr. Chen,},
  closing    = {Best regards,}
}
```

If multilingual support is ever revived, the label table belongs in a new shared
module rather than in either class, so the classes are not duplicated per
language.

Declaring a language is not translating one, and the profile's `language` key
(#288) does only the first. It records which language the author's own text is
in, so that the PDF's `/Lang` is true and a screen reader picks the right
voice. It changes no emitted string, loads no `babel` or `polyglossia`, and
sets no hyphenation; a document in French still supplies its own salutation and
closing, as above. So the key does not contradict this section: the toolkit's
strings stay English, and only the declaration follows the document.

### `careerdossier-typography.sty`

The engine guard, font loading, and the six semantic text roles — meaning, never
an implementation. The file's own header comment states the responsibilities.
It owns no color and no dimension.

### `careerdossier-theme.sty`

Semantic monochrome color, rule, and link tokens, and no dimension of any kind.
The file's own header comment states the responsibilities.

Raising `\hyphenpenalty` from `50` to `500` removed 18 line-end hyphens from the
committed examples and created 10 lines looser than badness 99. Most of the
hyphens, 48 of 56, were in the statements, which are continuous prose.
Forbidding hyphenation outright gave 68 overfull boxes across the fixture
sweep. `\exhyphenpenalty`, which prices only the hyphens an author typed,
changed no committed example between `50` and `1000`.

### `careerdossier-components.sty`

The reusable rendered pieces every class arranges: identity, furniture, section
rule, contact line, and entry primitives. The file's own header comment states
the responsibilities in full. It owns neither links nor PDF document metadata:
it loads `careerdossier-links.sty` and `careerdossier-metadata.sty`, below, so
that every class reaches both through the `\RequirePackage` list it already
has.

Three boundary questions this package answers are recorded where they were
decided, not restated here. Each mechanism is commented at the code that
implements it in `careerdossier-components.sty`; each decision is in its issue.

| Question | The answer, in one line | Decided in |
|---|---|---|
| Why one stack serves both header shapes | The identity block and the statement header are the same sequence of optional lines, so *position* decides which gap token applies rather than presence — the defect that let an absent `headline` change the gap below the name. | #204, #224, #252 |
| Why `medium=print\|screen` resolves here | The classes validate the public value and forward it, but what it decides — whether page furniture is emitted at all — is owned here, so the policy exists once instead of once per class. Its link half is handed to `careerdossier-links.sty` through one setter. | #184, #465 |
| Why the de-emphasis role resolves here | `muted` combines a shape from typography with a color from theme, and the dependency direction forbids either module from reaching into the other. This one loads both. | #271, #324 |

Optional fields follow the project-wide rule: collect the present fields, then
insert separators between them, so an absent `phone` leaves no separator behind.

#### Where a record document may break

The resume and the CV decide which boundaries may end a page. Every vertical
token is rigid and every class is `\raggedbottom`, so every break short of an
overfull page costs the same and TeX takes the last legal one that fits. A
penalty below `10000` therefore changes little: what matters is which
boundaries are legal.

**The section heading.** A penalty after the section rule does not say "keep
the heading with its first few lines". It says "keep the heading with everything
up to the next legal breakpoint", which has no limit. The keep is therefore set
only when fewer than `\CDossierSectionNeedLines` lines remain on the page. If
the heading and its first unbreakable block fit, they stay; if not, both move.
The hole a moved heading leaves is then always smaller than that bound, and a
short section that fits whole is never moved. The bound is nine lines because
the largest block a heading commits, a subsection followed by an entry with two
or more bullets, takes 8.15. The keeps that must hold use private constants and
not `\CDossierHeadingKeepPenalty`, so a document that lowers that token does
not weaken them.

**The bullet list.** One penalty for every item boundary cannot protect the
edges of a list, because TeX would still pick the boundary that strands a single
bullet. The penalty depends on the item's position, and the guards at the two
edges apply only when the edge item is one typeset line. Guards that counted
items would combine: in a list of three items they would forbid both
boundaries, and the whole entry would become one unbreakable block. The club
and widow penalties protect the longer items, so no single line is left alone
on either side of a break. The line counts come from the previous run through
the auxiliary file. Until they are known, both guards apply.

### `careerdossier-links.sty`

Every link the toolkit emits and how a link looks: the decoration role
`\CDossierLinkStyle` and its `\CDossierPlainLinks` suppression, the `\href`
hook that reaches an author's own anchor text, the single link chokepoint with
its `#` rewrite, scheme normalization, `\CDossierLink`, the one-time warning
when `hyperref` is absent, and the profile fields that become links. It lays out
nothing and does not load `hyperref`. The file's own header comment states the
responsibilities and its interfaces, and comments the two mechanisms that reach
outside it — the `\href` hook against hyperref's `\hyper@link@`, and why
`lua-ul` draws the link rule and `ulem` was rejected on measurement. Neither is
restated here.

| Question | The answer, in one line | Decided in |
|---|---|---|
| Why links are not part of `careerdossier-components` | Nothing else in that package called into the link layer; its one real dependency, the link half of `medium`, now arrives through a setter, so the dependency runs one way. The analysis is on the issue. | #465 |
| Why its warnings still say `careerdossier-components` | That is what the log has always said and what the regression baselines pin, so the move changed no output. | #465 |

### `careerdossier-metadata.sty`

The document's derived PDF metadata: `/Title` and `/Author` from the profile's
`name` and the document type a class declares, `/Lang` from the profile's
`language` or `en`, and the `/DisplayDocTitle` viewer preference. It renders
nothing, carries no dimension, and does not load `hyperref`. Its one inbound
interface is the private
`doctype` declaration each class makes once. The file's own header comment
states the responsibilities; timing, precedence on both build paths, and the
ordering against `hyperref` are commented at the implementation.

| Question | The answer, in one line | Decided in |
|---|---|---|
| Why PDF document metadata is derived in a shared package | `/Title`, `/Author`, and `/Lang` derive from profile data, so one implementation serves every class; the class contributes only the document type. | #276 |
| Why it is not part of `careerdossier-components` | It shares no code with the rendered parts, and has its own suite, `make metadata`; `careerdossier-components` loads it, so no class loads it by name. | #464 |
| Why the language is a profile key, not a class option | Language is profile data, not a layout decision, so `careerdossier-base.sty` owns and checks it beside the other profile keys and this package only reads it; a class option would repeat one declaration in four classes. | #288 |

### `careerdossier-resume.cls`

Resume-specific page behavior for the English industry dossier. The file's own
header comment states the responsibilities. Reusable contact or identity logic
belongs in `careerdossier-components.sty`, not in the class.

### `careerdossier-letter.cls`

Industry and academic cover-letter behavior, the two families separated by a
label- and metadata-only `family` option rather than by a second class. The
file's own header comment states the responsibilities.

### `careerdossier-statement.cls`

The shared statement document model approved in issue #103: one class, seven
documented `type` values, no type-specific schema. The file's own header comment
states the
responsibilities, why its headings are restyled rather than replaced (#177),
and which fields are profile-scoped rather than document-scoped.

Paper and body font are cross-class contracts rather than statement decisions:
every class implements `paper=letter|a4` (#105) and `bodyfont=serif|sans`
(#119), Letter and serif remaining the defaults, and no class introduces an
option name of its own for either. Named and per-role font combinations are not
offered (`AGENTS.md`, "Settled decisions").

### `careerdossier-cv.cls`

Academic-CV behavior, including the dependency-free manual-publication list.
The file's own header comment states
the responsibilities and the must-nots. It does not load
`careerdossier-biblatex.sty` — see "Dependency direction" above for why that
separation is architectural.

### `careerdossier-biblatex.sty`

Optional. The opt-in boundary around BibLaTeX and Biber: the fixed academic
profile and author emphasis, and nothing else. The file's own header comment
states the responsibilities and the must-nots; the one that is an architectural
constraint
rather than a scope decision — that `careerdossier-cv.cls` must not load it — is
under "Dependency direction" above.

## Class and package construction

### Build on a stable base class

Use `\LoadClass` rather than reimplementing LaTeX's entire page, list, footnote,
and section machinery. `article` is a suitable base for the resume; the letter
class may build on `article` or `letter` if its output order is tested. Override
only what the document type requires.

### File identification and engine requirement

Every file should identify itself and its minimum kernel date:

```tex
\NeedsTeXFormat{LaTeX2e}[2024-11-01]
\ProvidesExplClass
  {<file name>}
  {<date>}
  {<version>}
  {<description>}
```

A package uses `\ProvidesExplPackage`. `make lint` holds every file's date and
version equal, and `MAINTAINING.md`, "Release procedure", says when they change.

Choose the actual date based on the newest kernel interface used. Here that is
`\tag_suspend:n`, the newest one known to be used:
`careerdossier-components.sty` calls it on the untagged path, where no tagging
package is loaded, and the kernel defines a placeholder for it only from its
2024-11-01 release (the kernel's `doc/latex/base/changes.txt` lists it under
that release).

Fail early and clearly under the wrong engine (the canonical check lives in
`careerdossier-typography.sty`). Do not allow pdfLaTeX or XeLaTeX to proceed
until a late, confusing font error appears. LuaLaTeX is the supported engine.

### Dependencies

- Load packages with `\RequirePackage`, not primitive `\input`.
- Specify a minimum version date when relying on a recent feature.
- Keep the dependency set small.
- Consult current package manuals and the tagging-status table before adding a
  dependency.
- Prefer kernel hooks through `\AddToHook` over legacy `every...` packages or
  direct patching.
- Avoid redefining unsupported LaTeX internals. Commands containing `@` are
  generally internal and may change.
- Use LaTeX box commands rather than TeX primitives where practical.

## Public and internal surfaces

`CONTRIBUTING.md`, "Coding conventions", owns the naming and interface rules;
the manual's section "Compatibility" owns what publishing a name commits the
project to. Neither is restated here. What belongs to this document is which
surface owns what:

- The manual, `doc/careerdossier.tex`, describes every public name.
- Key families are split by responsibility rather than pooled into one global
  family:

  ```text
  class options    cdossier/resume      cdossier/letter
                   cdossier/cv          cdossier/statement
  package options  cdossier/tokens      cdossier/typography
                   cdossier/components
  setup commands   cdossier/profile     cdossier/letterdata
                   cdossier/statementdata
  sections         cdossier/section     cdossier/cv/section
                   cdossier/statement/section
  entries          cdossier/entry       cdossier/cv/entry
  publications     cdossier/publications
                   cdossier/publication
  bibliography     cdossier/biblatex/highlight
  ```

  `cdossier/section` and `cdossier/entry` are the resume's. The Work's
  `\keys_define:nn` calls are the authority for this list.

- Profile and letter setup values are document-global; formatting stays local to
  the component or environment that sets it, so an entry or list must not leak
  spacing or fonts into what follows. Grouping is the scoping mechanism, which
  makes local-versus-global a design decision here, not an implementation
  detail.
- `careerdossier-base.sty` validates and stores the profile fields.
  `careerdossier-components.sty` emits the contact line in one canonical order
  whatever the input order, and omits an absent optional field without leaving
  a separator. The extraction suites depend on both.

## Text extraction and tagging

What a generated PDF's text layer, reading order, Unicode mapping, and tagged
structure have to do, and why. The manual's section "Keeping your text
extractable" gives authors the advice that follows from these rules;
`tests/README.md` owns how each one is checked; and `MAINTAINING.md`, "External
references", lists the outside sources behind them.

### What "ATS-friendly" means, and the layout rules that follow

Treat ATS-friendly as a testable set of properties, not a marketing label.

A generated document is ATS-friendly enough to release only when:

- every meaningful character is selectable and extractable;
- extracted text uses the intended Unicode characters, not missing glyphs,
  Private Use Area code points, presentation-form ligatures, or replacement
  characters;
- extraction follows the intended top-to-bottom reading order;
- headings, names, organizations, job titles, dates, contact details, and URLs
  remain recognizable;
- visible words remain whole, with sensible spaces between them;
- the PDF contains no scanned or outlined substitute for meaningful text;
- all fonts used for meaningful text are embedded or otherwise reliably
  available to the PDF consumer;
- the document remains readable without color and without hyperlink behavior;
- the portal's parsed preview or autofill is correct when such a preview is
  available;
- the PDF remains easy for a human to skim; and
- the employer accepts a PDF at all.

These properties improve the odds of successful parsing and nothing more; the
manual's section "Keeping your text extractable" tells authors what they do not
control.

#### Three related but distinct targets

| Target         | Main question                                                             | Useful evidence                                                 | What it does not prove           |
| -------------- | ------------------------------------------------------------------------- | --------------------------------------------------------------- | -------------------------------- |
| ATS extraction | Can a parser recover the words and associate them in a sensible order?    | `pdftotext`, copy/paste, portal autofill                        | Accessibility or correct tagging |
| Accessibility  | Can assistive technology understand the document's structure and meaning? | tagged-PDF inspection, PDF/UA validation, screen-reader testing | ATS field recognition            |
| Visual quality | Can a recruiter read and scan the document comfortably?                   | rendered-page inspection, print test, zoom test                 | text-layer correctness           |

A tagged PDF can still have a poor extraction order. An untagged PDF can
sometimes extract cleanly. A beautiful PDF can fail both. Test all three.

#### Constructs that must not carry essential content

The manual's section "Keeping your text extractable" lists them for authors,
and the classes follow the same list. Some of them can generate extractable
PDFs in controlled cases. They remain high-risk because different extractors
make different ordering decisions. The default output should avoid the entire
class of failure. The rule underneath all of them: the implementation may change
font, spacing, weight, or alignment, but it must never move a later semantic
block to an earlier visual position.

The same rule governs the interface. Do not define layout-only commands such as
`\LeftColumn`, `\RightColumn`, or `\SkillBar`; define semantic ones, so that a
document's structure survives being flattened into a single stream of text.

#### Dates and right alignment

An entry's dates and location can sit in a right-hand column, set against the
margin opposite the title; inline on the entry's own line after it; or in the
column with a dotted leader filling the space before them. The column is the
default: it is the conventional form for a career document and
the fastest for a human to scan.

That choice is not free, because a right-hand column is a second column, and an
extractor infers reading order from geometry rather than from the source. Once
the column's vertical band stops being distinct from the material below it, the
page can be read as two columns and the whole left one emitted first — so an
entry's dates arrive after its bullets, or after the page folio, instead of
with the entry they belong to. It is a property of the layout rather than of
the tagging, and consumers differ on whether they show it.

Two rules follow. A right-aligned column is only ever as safe as the vertical
space beneath the heading that carries it, so that space is a deliberate design
value and not whatever the vertical rhythm happens to leave. And the risk
belongs to the page rather than to the entry, so no invisible refinement of the
entry removes it. There are two ways out: have no column at all, which is what
the inline form is for, or fill the column's gap with visible ink, which is
what the leader form is for. The leader's dots then appear in the extracted
text too.

#### Page geometry and furniture

Margins are a small set of presets rather than a free dimension. The measure a
career document is set to is a design decision, and a continuum invites tuning
a page until the content fits instead of until it reads.

Page furniture answers one question: could this page become separated from its
fellows? On paper it can, so a repeated identity and a position marker let a
reader reassemble the document. On screen it cannot, so both are noise. A
single-sheet document needs neither under either condition.

Every spacing decision a document can reach is a named value rather than a
number written where it is used. A number can only be changed where it sits; a
named one can be related to its neighbors and held to a bound when something
outside the design turns out to depend on it.

### Typography and fonts

#### Font choice is a build dependency

What a font displays and what it extracts to depend on far more than its name:
on the exact files behind each of the four faces, on which optional
substitutions are active, on the shaping the renderer applies, and on the
mapping the file carries from glyph back to character. Change any of them and
the text layer can change while the page does not.

So a font and the way it is used are one dependency, tested together. Do not
call a font ATS-safe on the strength of its family name, and do not let a
default resolve through whatever is installed: two people naming the same
family can hold different files.

#### Package default versus user-selected fonts

A font earns its place in the default not by being safe — no font is — but by
being widely distributed with the toolchain and reproducibly testable. Those
two properties are what make a claim about extraction mean anything: everyone
who builds the document gets the same files, and the claim can be re-checked
against them.

That is also the boundary. Choosing among a small set of tested profiles is
part of the interface; reaching past it to arbitrary installed fonts, or
selecting a different face per role, is not. Those documents can be built, but
they leave the tested combination, and nothing measured about the default
carries over to them.

#### Prefer literal Unicode source

Source is UTF-8 and characters are themselves. Nobody should have to spell
`Zoë`, `José`, `Łukasz`, or `İpek` with accent macros to accommodate an engine,
and a name is the most likely place a career document will carry a character
outside ASCII — so the round trip from source character to extracted character
is a property the design owes its users, not a nicety.

#### Ligatures and alternate glyphs

The visible glyph and the extracted text are different layers. A ligature can
display as one glyph and must still extract as the characters it stands for. An
alternate punctuation glyph can look exactly right on the page and extract as a
private-use code point that means nothing to any reader but the font that
supplied it.

A font's own version can change that behavior without anything in the document
changing, which has happened in the wild to a widely used family. So a font and
the feature set it is used with are a build dependency: the pair is tested, not
assumed, and a face that passes with one feature set has been tested with that
set alone.

The default is therefore conservative — optional ligature and alternate
substitutions are switched off, and figures are lining — with three
qualifications that keep the rule from overreaching.

Required shaping is not optional and is never disabled indiscriminately; other
scripts depend on it, and switching it off to make extraction tidier would
break the text it was protecting. Disabling
substitutions changes metrics slightly, so kerning, line breaks, and page
breaks move with it — a typographic decision, not only an extraction one. And a
document that selects arbitrary font features has left the tested combination:
the extraction guarantee does not extend to it until that document's own output
is checked.

#### What a file claims about its own text

A PDF can carry a machine-readable assertion of what its text _really_ says,
running alongside the glyphs that display it. The intent is redundancy: a
consumer that cannot read the glyphs correctly can read the assertion instead.
This package emits no such assertion at word level — specifically, no per-word
`/ActualText` span — and would not even if the engine offered to generate them.

The reason is that redundancy here is not free. Two layers can disagree, and
consumers do not agree on which to trust: one that reads the assertions
concatenates them and loses the boundary between adjacent words, while one that
falls back to glyph positions keeps it. The same file then yields different
text to different readers, and the divergent reader is not an exotic one — it
is the framework behind a major platform's built-in viewer, its search
indexing, and its ordinary copy and paste. A document pasted out of a preview
window is exactly the text an applicant-tracking system goes on to tokenize.

The general form of the problem is that no self-description a file carries is
sufficient evidence about its own text:

- consumers vary in whether and how they honor such an assertion, and
  honoring it can be worse than ignoring it;
- a document may carry several fonts with different character mappings;
- a mapping table can be present and still be incomplete or wrong;
- correct character mapping establishes nothing about reading order; and
- an assertion can simply disagree with what is on the page.

So the presence of the metadata proves nothing. What settles the question is
comparing extracted output against text already known to be correct — and
because the disagreement lives in the consumer rather than in the file, more
than one consumer has to be asked. A defect that none of the readers you
happened to try can see is still a defect.

This concerns the text layer alone, and is not a tagging or conformance claim
of any kind.

### Copy-paste integrity

An address a reader copies out of the document must paste back exactly, into a
browser or into a mail client. Stated so it can be checked, that is two
conditions: the address must not break into several words inside one visual
line, and where it legitimately wraps, its fragments must rejoin into exactly
the address that was written.

Nothing about the characters causes this to fail — the typesetting does. An
extractor rebuilds words from the spacing between glyphs, so an address that a
justified line has stretched apart arrives as separated pieces: a defect in the
text layer, invisible on the printed page. Any decision that puts elasticity
inside an address is therefore an extraction decision, even when it changes no
text.

Addresses appear in three settings and each takes its own answer. One set as a
measured item of its own is safe by construction, because nothing justifies it.
One set inside justified prose, as a bibliography entry is, is not: elasticity
there is removed outright rather than limited, because a limit only bounds the
ordinary case and typesetting will exceed it to avoid a worse-looking line. An
address written into body text fails the opposite way — left to ordinary
paragraph breaking it is hyphenated, and the pasted result carries a hyphen
that was never in it, which no word-boundary check can notice because a hyphen
is a legitimate character in a legitimate word. Body text therefore uses a link
form whose break points add no hyphen, so a wrapped address still rejoins
exactly.

Adding no hyphen is not the whole rule: an address must also never end a line on
a hyphen it already contains. A plain-text extractor reads a line-final hyphen
as a soft hyphen and removes it when it joins the lines, so the real character
is lost and the address no longer resolves — the inserted-hyphen defect in
reverse. A break that would fall after such a hyphen belongs before it, where
the hyphen opens the next line and nothing mistakes it for hyphenation.

The same constraint governs decoration. An underline must be drawn over an
address rather than around it: anything that re-boxes text in order to decorate
it rebuilds the spaces inside it, and the text layer changes while the page
looks identical.

One consequence decides how any of this can be checked. In extracted text a
legitimate wrap and a split address look alike — both are whitespace. Telling
them apart needs the geometry: fragments on different visual lines are a wrap,
fragments sharing a line are the defect. And the spacing at which an extractor
decides to start a new word is that extractor's own business, so the guarantee
is only ever as broad as the extraction models actually checked.

### Tagged PDF and accessibility

Tagged structure gives a document a semantic tree a consumer can read instead
of inferring one from geometry. It is worth supporting, and it guarantees
nothing about extraction: a tagged file can still extract in the wrong order,
and an untagged one can extract cleanly. The two are separate targets and are
tested separately.

Tagging is opt-in, and it is the document's decision rather than the class's.
The declaration that enables it has to precede the class, so a class cannot
turn it on for a document that did not ask; that follows from where the
declaration must sit, and no internal late call is equivalent to it. The
documentation says so rather than implying otherwise.

Because it is opt-in, the untagged path is the one every document gets by
default, and it must be provably unchanged whenever tagging code moves. Paired
output — the same document built both ways — is the only evidence that settles
it. Neither path asks the author to declare metadata: the classes derive the
document's title, ask the viewer to display it, and record the language, on
both.

Kernel support for tagging is still changing, so treat every dependency's
tagging status as something to check rather than assume, and re-check it each
release. Two limits follow from that. Claim no conformance — accessibility
standard or otherwise — without a validator run and a manual inspection of the
exact output being released; a validator alone establishes only the half it
covers. And where strict conformance is an application requirement, say plainly
that the current scope may not meet it rather than leaving it to be inferred.

Three rules bind package code on this path: use current kernel hooks instead of
patching the output routine; do not use fake math merely for vertical
alignment; and mark decorative content as an artifact through the supported
tagging interfaces, so that a consumer reading the tree is never handed
furniture as content.

#### What validation establishes, and what it does not

A validator result describes the artifact validated and nothing beyond it.
Named fixtures passing is not a conformance claim for a document with different
content, different packages, or graphics; such a document is unvalidated until
it is itself validated, and no default may be flipped on the strength of the
fixtures alone.

Validation is also only half the evidence. A validator establishes that
structure exists and is well formed; only a person listening establishes that
the document _reads_ — that decorative rules and repeated page furniture stay
silent, and that headings, entries, and contact lines arrive in a sensible
order. One screen reader passing is evidence rather than proof, because
implementations differ in how they consume the tree, so a result on one
platform says nothing about another.

#### Tagged bibliography output

Bibliography tagging depends on work upstream of this package, so its output is
measured and not claimed. A fixture that records how it currently behaves is
deliberately non-blocking: a failure there does not gate the supported profiles
unless the cause is this package's own code. The result is recorded, not
advertised — the difference between knowing how something behaves and offering
it as a feature.

#### Heading levels

A tagged document is consumed two ways, and they are not equivalent. Reading
straight through visits every leaf in document order; jumping by heading visits
only the heading elements, in order, and skips everything between them. A
document that is correct under the first can be unusable under the second.

Two rules follow. The document's identity — the person's name — is its one
top-level heading, and it precedes every other heading in source order, because
a name that carries no heading role is simply unreachable by heading
navigation, and a section heading left at the top level announces itself as a
peer of the document rather than a part of it. And beneath it the levels are
unskipped: each level down is a real containment step, so a group inside a
section takes the next level rather than being promoted to a peer of the
section that holds it.

A skipped level is also a validation failure, so this is not only a matter of
taste.

#### Section divisions

A heading names a region; it does not create one. The division that carries the
region has to enclose the content it introduces, or a consumer is told where a
section starts and never where it ends, and everything after the first heading
collapses into one flat run.

Two things follow from that. A heading and the material beneath it belong to
one division, so a document's regions nest the way its headings do. And
decoration that accompanies a heading — a rule beneath it, for instance — is
furniture rather than content, so it stays outside the structure and
contributes nothing to the tree.

#### What the tree must say

A structure element's own text is not what an extractor reconstructs from glyph
positions; it is what a consumer reading the tree is handed directly. Two
pieces of content separated by nothing but positioning carry no boundary in
that text even though the page shows a gap, so a word boundary that exists only
as geometry has to be made real. Every extraction check in the project is blind
to this by construction, because all of them rebuild words from geometry —
which is why the tree is checked on its own terms rather than through them.

The committed `tests/tagging/*.structure.txt` baselines are the trees these
rules produce, and are what a change to any of them has to be diffed against.

## Error and warning strategy

Errors should be:

- early when possible;
- specific;
- actionable;
- tied to a public command or key.

Example, from `careerdossier-base.sty`, with the problem in the first argument
and the correction in the second:

```tex
\msg_new:nnnn { careerdossier-base } { missing-field }
  { The~required~profile~field~'#1'~is~not~set. }
  {
    Provide~'#1'~with~\c_backslash_str CDossierSetup~before~rendering~
    identity~content.
  }
```

Warnings should identify:

- what was unusual;
- what output may be affected;
- what the user can change.

Do not expose raw low-level TeX errors when the package can detect the problem
first.

Declare each message with `\msg_new:nnnn` under the module's own name, and raise
it with `\msg_error:…`, `\msg_warning:…`, or `\msg_fatal:…`. A warning prints
only its first text, so declare it with `\msg_new:nnn` and put the correction in
that text. Every error should state what failed and what the user should change.

Conditions worth diagnosing include: compilation under the wrong engine; an
unavailable selected font; an unsupported option value; a missing applicant name;
and duplicate critical metadata. Do not silently fall back from an unavailable
requested font to an arbitrary system font.
