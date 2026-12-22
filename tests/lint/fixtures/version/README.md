# Version-declaration fixtures

Each subdirectory here is a complete miniature Work — a `manifest.txt` with a
"The Work" section and the sources it lists — and pins one verdict of
`tests/lint/run-version-declarations.sh` (issue #258).

They are lint input, not LaTeX: they are never compiled, are not part of the
Work, and their sources are named `lintfixture-*` rather than `careerdossier-*`
so that `build.lua`'s `careerdossier-*.sty` source glob cannot pick them up.
Their manifests define only themselves; the repository's own `manifest.txt`
remains the one that defines the Work.

| Tree | Expected verdict |
| --- | --- |
| `consistent/` | `OK` |
| `version-mismatch/` | `VERSION MISMATCH` |
| `date-mismatch/` | `DATE MISMATCH` |
| `wrong-name/` | `NAME MISMATCH` |
| `no-declaration/` | `NO DECLARATION` |
| `unparseable/` | `UNPARSEABLE DECLARATION` |
| `missing-file/` | `MISSING FILE` |
| `not-in-manifest/` | `NOT IN MANIFEST` |

In `wrong-name/`, the third source declares a name its filename does not carry;
its version and date agree with the other two sources, so only that verdict can
fire.

Every tree but `missing-file/` carries three sources, and the defective one is
the third. `missing-file/` holds two, because its defect is a third entry in the
manifest with no source. The lint takes the commonest date and version as its
reference, so two agreeing files and one outlier show that it names the outlier;
with two files a mismatch would be a tie.
