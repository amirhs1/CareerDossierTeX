<!-- tokenfixture-testing-notable.md — the table the rendering check reads is absent.

The heading is a near-miss of the real one, as a heading renamed in an edit
would be. The lint must report NO TABLE FOUND, never "no mismatches". -->

### Spacing tokens: reporting a value

Renamed, so the parser cannot find it.

| Token                       | Rendered by     | At the boundary |
| --------------------------- | --------------- | --------------- |
| `\CDossierFixtureAboveSkip` | `fixture-edges` | block → heading |
| `\CDossierFixtureBelowSkip` | `fixture-edges` | heading → block |
