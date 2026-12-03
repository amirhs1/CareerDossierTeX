# Module-graph fixtures

Each subdirectory here is a miniature Work of two files, an owner and a
caller, and pins one verdict of `tests/lint/run-module-graph.sh` (issue #731).
The lint takes a file's module from the last hyphen-separated part of its
name, so `lintfixture-base.sty` is module `base`.

They are lint input, not LaTeX: they are never compiled, are not part of the
Work, and are named `lintfixture-*` rather than `careerdossier-*` so that
`build.lua`'s `careerdossier-*.sty` source glob cannot pick them up.

| Tree | Expected verdict | Count | Defect |
| --- | --- | --- | --- |
| `ok/` | none | 0 | none; the class also names a private name in a comment, which is not a use |
| `no-declaration/` | `NO DECLARATION` | 1 | the class has no `Offers:` line |
| `undeclared-call/` | `UNDECLARED CALL` | 1 | the class calls a name base defines but does not offer |
| `stale-offer/` | `STALE OFFER` | 2 | base offers a name it does not define, and one nobody uses |
| `undeclared-internal/` | `UNDECLARED INTERNAL` | 2 | the class reads `\@filesw`, and `@abspage@last` through `\use:c`, undeclared |
| `stale-read/` | `STALE READ` | 1 | base declares `\@gobble` and never reads it |
| `against-direction/` | `AGAINST DIRECTION` | 2 | base requires a class, and calls `\LoadClass` |
| `forbidden-edge/` | `FORBIDDEN EDGE` | 2 | the class requires `biblatex` and `careerdossier-biblatex` |

Every tree but `ok/` differs from it only in the defect its row names, so a
tree that reported anything else would show the lint judging the wrong thing.
