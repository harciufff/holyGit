# Tournament score sheet (coordinator)

Rubric 0-5 each. Fixtures rendered at 100/140 cols under `snapshots/tournament/{a,b,c}/`.

| Renderer | Curve readability | Merge clarity | Color coherence | Density | Alignment | Glyph safety | Perf 2000 | Total |
|---|---|---|---|---|---|---|---|---|
| A orthogonal | 5 | 5 | 5 | 4 | 5 | 5 | 5 | 34 |
| B kitty | 4 | 4 | 5 | 4 | 5 | 4 (PUA only on Kitty/Ghostty; fallback A) | 5 | 31 |
| C compact | 3 | 3 | 4 | 5 | 4 | 5 | 5 | 29 |

Winner: A orthogonal. 2-column lane pitch makes every fork/merge traceable top-to-bottom; dot=pill=lane color; full author/date/hash columns stay aligned; subject gets the remaining width.
B keeps identical geometry but its PUA branch glyphs are terminal-dependent (flag only, fallback A).
C is densest and adds initials but diagonals lose merge clarity.
