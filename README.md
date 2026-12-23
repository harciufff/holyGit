# holyGit

> your agents commit the sins. holyGit shows you the graph.

A read-mostly Git graph visualizer TUI written in [Blood](https://github.com/anomalyco/blood), for a developer whose AI agents do the committing. See `AGENTS.md` for the full spec.

## Build and run (one command each)

Linux (Arch VM, arm64) and macOS Apple Silicon (Ghostty on both). Blood 0.0.20 is pinned; install Blood first:

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh && sh install.sh
export PATH="$HOME/.blood/bin:$PATH"
```

Linux:

```sh
export PATH="$HOME/.blood/bin:$PATH"; blood build holygit.main -o ./holy && ./holy /path/to/repo
```

macOS (Apple Silicon, same command; rebuild there — a Linux binary does not run on macOS):

```sh
export PATH="$HOME/.blood/bin:$PATH"; blood build holygit.main -o ./holy && ./holy /path/to/repo
```

Pass the repo path as the first argument (or run from inside the repo with no argument). `q` quits, `Ctrl-C` quits.

Tests: `blood check && blood test` (headless, no terminal needed). They create throwaway repos under `/tmp`; they never touch your real repos.

## Keys

| Key | Graph | Worktrees | Diff |
|---|---|---|---|
| `j` / `k` | move down / up | move card | scroll |
| `g` / `G` | top / bottom | top / bottom | top / bottom |
| `Ctrl-d` / `Ctrl-u` | half page | | half page |
| `Tab` | worktrees | graph | |
| `/` | search (substring over subject + hash) | | |
| `y` | copy full hash (OSC 52) | | |
| `Enter` | open diff | filter graph to branch | |
| `r` | revert confirmation modal | | |
| `u` | undo holyGit's own last revert | | |
| `R` | refresh | refresh | |
| `Esc` | clear filter | clear filter | back to graph |
| `?` | help | help | |
| `q` | quit | quit | back to graph |

## Safety model

- Read-mostly. The only writes are `git revert --no-edit <hash>` (after a confirmation modal showing the exact command) and `u`, which reverts the revert commit holyGit itself just made.
- Merge commits are refused with a clear message (reverting a merge needs `-m 1`, not in the MVP).
- No `reset --hard`, no force, no destructive command exists anywhere in the codebase.
- Git failures (not a repo, missing binary, bad hash) are surfaced in the status bar; the UI stays alive.
- Reads use `git log --all --topo-order`, `git worktree list --porcelain`, `status --porcelain`, `rev-list --left-right --count`, `show`, `rev-parse`; nothing takes the index lock.

## Layout

Two full-screen views and a one-line status bar; no sidebars. No emoji. Lane colors come from a fixed six-color palette, stable per lane column.

## Binary name

The built binary is `holy` (`blood build holygit.main -o ./holy`).

## Blood version and workarounds

Pinned Blood: **0.0.20** (repo commit `78fbca7d3a2039fabeca2322023fe77c1a821568`).

No compiler breakages to report, so `repros/` is empty. Two deliberate workarounds, all in lane code (grep `BLOOD-WORKAROUND`):

- `// BLOOD-WORKAROUND:` none required. `holygit.filtered_commits` originally returned empty for an empty filter; fixed at contract level instead of worked around.
- Subprocess capture uses `std.sys.Process.run_status` with `provide { std.sys.SystemProcess }`; this is the supported API, not a workaround.

## Cut at the 60-minute timebox

- Syntax highlighting in the diff (plain red/green + header/hunk colors).
- Same-file conflict warning between worktrees (`has_conflict` is conservative `false`).
- Live background polling of `.git` — refresh is on `R` (and on startup); structure left for a wake-channel task.
- Fuzzy search replaced by case-insensitive substring search over subjects and hashes.


## Pixel graph (Kitty graphics, default auto)

In Ghostty (Linux VM and macOS), `./holy [repo]` automatically detects Kitty
graphics + cell pixels (`CSI 16 t`) and draws the graph gutter as a 2x
supersampled RGBA image (anti-aliased Bezier merges, centered `●`/`○` dots).
Text stays the normal TUI.

- `--graph=auto` (default): pixels when Ghostty/Kitty supports it, otherwise
  silent fallback to the cell renderer.
- `--graph=pixels`: attempt pixels (falls back if unsupported or no tty).
- `--graph=cells`: force the cell renderer (byte-identical fallback).

Build/run on Linux and macOS:
`blood build -o ./holy && ./holy /path/to/repo`

### Pixel spacing tunables

`--lane-pitch=3.0` (lane pitch = value * cell_w), `--dot-scale=1.0`
(dot radius 0.26*cell_h * scale), `--line-scale=1.0` (line stroke
max(2px, 0.10*cell_h) * scale). Ranges: dot 0.5-2.0, pitch 1.5-4.0,
line 0.5-2.5; invalid values are ignored.

Crossing halo: through lanes are drawn first; connectors are stroked with an
opaque dark halo (stroke+3px) before their slot color; dots get a +2px halo;
selection ring is drawn last. Default lane pitch 3.0*cell_w (2.35 below 110 cols), cap 20 cols.

Seamless canvas: one RGBA buffer per viewport (no scaling: s=pxw,v=pxh,
c=cols,r=rows). Vertical lanes are drawn once as continuous paths; connectors
use destination-out alpha-erase halos (never painted background); dots erase
only inside their radius so curves stay attached; selection ring drawn last.


## Repository layout

- `src/app/`: `main.blood`, `shell.blood`, `contracts.blood`
- `src/git/`: `git.blood`, `watch.blood`, `conflicts.blood`, `fuzzy.blood`
- `src/graph/`: `graph_core.blood`, `graph_render.blood` (Gitunia port, MIT)
- `src/pixel/`: `pixel_raster.blood`, `pixel_protocol.blood`, `pixel_integration.blood`, `graphics_probe.blood`
- `src/views/`: `view_graph.blood`, `view_worktrees.blood`, `view_diff.blood`, `view_dirty.blood`
- `tests/`: all `*_tests.blood` suites; `fixtures/` holds the fixture contract/script
- `snapshots/`: current golden snapshots only; `holy` binary is no longer tracked
  (build with `blood build -o ./holy`).

Pixel renderer is edge-based: one path per parent-child relation, crossings get a
transparent erase disc only at computed intersections, dots drawn last, selection
ring last. No rails, no painted background halos.
