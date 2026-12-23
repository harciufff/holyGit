# holyGit — AGENTS.md

This file is the complete project brief for any coding agent working on
holyGit, regardless of which agent, model, or harness you are. Read it fully
before writing code. If anything here conflicts with a later instruction from
the maintainer (Harjeet), the later instruction wins; update this file in the
same commit so it never goes stale.

## What holyGit is

holyGit is a read-mostly Git graph visualizer TUI written in
[Blood](https://github.com/anomalyco/blood), built for a developer whose AI
agents do the committing. The human supervises: watches what landed on
`main`, checks which worktrees are alive, reads a diff, and occasionally
reverts something. That is the whole product.

holyGit is **not** a Git client. It does not stage, commit, stash, rebase,
blame, resolve conflicts, manage pull requests, or run a kanban board. Those
jobs belong to the agents and to Git itself. Every feature request gets one
question first: *does this help the human see what the agents did?* If not,
it is bloat and it does not go in.

The name is the idea: the commit graph is a holygit, and it is written in
Blood.

## Environment: Arch sandbox, Linux + macOS targets

This split matters; do not blur it.

- **Development happens inside an Arch Linux sandbox VM (OrbStack) on the
  maintainer's MacBook M4.** Agents, builds, and tests run there. Verify the
  actual machine before assuming anything: `uname -m` (expected arm64),
  `nproc`, `free -h`, `clang --version`, `git --version`, glibc version.
  Blood supports Linux arm64 (glibc 2.27+, Clang 16+) and macOS 15+ on Apple
  Silicon, but a Linux binary does not run on macOS.
- **Targets: Linux and macOS, both first-class.** Linux is not a dev-only
  stepping stone: holyGit must run properly on Linux (the maintainer uses
  it there daily, inside the VM and beyond) and on macOS Apple Silicon,
  Ghostty on both. The sandbox fully verifies the Linux build; it cannot
  verify the macOS build or host Ghostty rendering. The deliverable
  therefore includes exact one-command build/run instructions for both
  platforms, and the final report must state plainly what was verified in
  the VM vs what still needs the Mac host check. Never claim "works on
  macOS" from a Linux run, and never ship Linux-only behavior as "good
  enough" — parity is the requirement, Windows is the only non-goal.
- Write portable code: no `pbcopy`/`open`/BSD-isms, no GNU-only flags
  (`stat`, `date`, `sed`), no `/proc` assumptions in shipped code. Clipboard
  via OSC 52 escape (works through Ghostty and SSH into the VM). File
  watching must be polling-based or abstracted, since inotify (Linux) and
  kqueue/FSEvents (macOS) differ; polling `.git` is the MVP default.
- Keep the repo and lane worktrees on the VM's own filesystem, not on a
  shared macOS mount: file locking, watchers, and build speed all suffer on
  shared mounts.
- Five parallel agents share one VM. Check CPU/RAM first; stagger full
  builds/tests if the VM is small, and keep per-lane `blood check` scoped
  to its module.

## The user and the workflow

- One user first: Harjeet. Linux (Arch VM) and macOS on Apple Silicon, Ghostty terminal on both, Neovim,
  several AI agents running in parallel, typically one worktree per agent.
- He looks at the graph and almost nothing else. In other clients he hides
  the branch panel and the details panel because they are visual noise.
  holyGit therefore has **no sidebar, no fixed side panels, ever**. Two
  full-screen views and a one-line status bar. That is the layout.
- Theme and visual calm are a priority, not decoration: the graph is the
  thing he stares at, so it has to be beautiful. "Calm and expensive, like a
  radar, not like a dashboard."
- Keyboard-first, vim keys. Mouse support is welcome but never required.
- He works by dictating to agents and correcting them live. Keep reports
  short, concrete, and honest about what broke.

## Blood: rules of engagement

Blood is early pre-alpha (first public release v0.0.19, 2026-12-22). It will
change a lot, with no backward compatibility before 1.0. Treat it
accordingly:

1. **Never invent Blood APIs from memory.** You were not trained on Blood.
   Before using any API, check, in this order: `skills/blood/` in the Blood
   repo, the Blood guide, the relevant package README (`pkg/tui`,
   `pkg/terminal`, `pkg/fuzzy`, `pkg/syntax`, `pkg/diff`), and the package
   source. Cite the file you took an API from in your report when it is not
   obvious.
2. Set up Blood from https://github.com/anomalyco/blood and read its skill
   before the first line of code. Pin the Blood version the project uses and
   record it here when it changes:
   - Pinned Blood version: 0.0.20 (repo commit 78fbca7d3a2039fabeca2322023fe77c1a821568)._
3. Known-good building blocks (verify against the pinned version, they may
   move): `pkg/tui` (retained-frame TUI toolkit, virtualized `VList`,
   canvas, command palette, headless `tui.TestApp`), `pkg/terminal` (input
   decoding incl. Kitty keyboard and mouse, resize, host layer),
   `pkg/fuzzy` (search), `pkg/syntax` (highlighting), `pkg/diff` (unified
   patches). Prefer these over hand-rolling terminal code.
4. Expect manifest boilerplate: FFI opt-in and capability grants are needed
   for terminal access. Keep grants minimal and explain each one in the
   README.
5. **When Blood breaks, that is a deliverable, not an embarrassment.** If the
   compiler crashes, an API is missing, or behavior contradicts the docs:
   stop, reduce it to a minimal reproduction (smallest project that shows
   it), save it under `repros/` with a README stating Blood version,
   platform, expected vs actual, and report it. Do not silently hack around
   compiler bugs with workarounds that nobody can remove later; if a
   workaround is unavoidable, mark it `// BLOOD-WORKAROUND:` with a link to
   the repro.
6. `blood check` and `blood test` must pass clean before any commit that
   claims a feature works.

## Execution model: parallel lanes, 1-hour timebox

holyGit is built by parallel agents, not one agent working sequentially.
The default run is a **60-minute wall-clock timebox to a runnable MVP**.
Estimates in hours are a smell: if the work does not fit, cut scope using
the cut list below, never extend the clock silently.

- One **coordinator/integrator** owns `main`, the manifest, the shared
  contracts module, and final wiring. The coordinator does not build
  features; it freezes contracts, launches lanes, merges every ~15 minutes,
  and keeps `main` building (`blood check` clean) at all times.
- **Five lanes run in parallel**, each in its own git worktree and branch,
  each owning disjoint files:
  - `lane/git` — subprocess spawn/capture, Git parsers, diff fetch, revert
    command construction. No UI. Proves subprocess capture in its first
    5 minutes or escalates with a minimal repro.
  - `lane/graph` — lane layout algorithm (pure, heavily tested) and the
    graph view against mock fixtures.
  - `lane/shell` — tui runtime wiring, theme, status bar, view switching,
    help/search overlays, clipboard, live-refresh task, headless test
    harness.
  - `lane/worktrees` — worktree cards view, conflict warning, jump to
    filtered graph. Mock fixtures first, real data when `lane/git` lands.
  - `lane/diff` — diff view, revert confirmation modal, undo of
    holyGit's own actions, error surfacing.
- Before launching, the coordinator checks the sandbox can hold 5 agents
  (CPU/RAM/disk). If it truly cannot, run 3 lanes (merge shell into graph,
  diff into git) and state why in one line. Do not ask the maintainer.
- **Contracts freeze at minute 10**: shared types (`Commit`, `WorktreeInfo`,
  `AppState`, `Msg`, `Theme`) plus mock fixtures, so no lane ever blocks on
  another lane's finished code. Contract changes after the freeze go through
  the coordinator and are broadcast to all lanes.
- No lane edits another lane's files or shared files. Lanes commit small and
  often to their own branch and report in ≤5 lines (done / blocked / needs
  contract change). A lane stuck >10 minutes gets killed; the coordinator
  takes its partial work and reassigns or cuts.
- Timeline: minute 0–10 setup + contracts, 10–40 lanes build in parallel,
  40–55 integration against a /tmp fixture repo, 55–60 README + report.
  Check-ins at minute 10, 40, 60 only.
- **Cut list, in order**: syntax highlighting in diff; same-file conflict
  warning; fuzzy search → substring; live refresh → `R` key + on focus;
  undo → revert confirmation only. Never cut: graph view, worktrees view,
  diff, revert confirmation, vim keys, no-sidebar layout, layout/parser
  tests.

## Phase 0 — spikes (inside the lanes, not before them)

The spikes run as the first task of their lane, in parallel, not as a
sequential gate. They must pass on the maintainer's machine class
(macOS Apple Silicon, Ghostty):

1. Run the `pkg/tui` counter example from the Blood repo. Confirm raw input,
   resize handling, and clean quit (`q`, Ctrl-C) with the terminal restored.
2. Spawn `git log` as a subprocess from Blood and capture stdout. This is
   the riskiest unknown. If the process API cannot do this, stop and report
   with a repro; do not fake data.
3. Render a virtualized list of 10,000 rows and scroll with `j`/`k`.
   Confirm it is smooth and memory stays flat.

## Product spec (MVP)

Two full-screen views, `Tab` switches. A one-line status bar at the bottom:
repo name, current branch, ahead/behind vs upstream, transient messages,
dimmed key hints. One help overlay on `?`. Nothing else on screen.

### View 1: Graph (default)

- Full-width commit graph, one row per commit: colored lanes, branch and
  remote labels as colored chips on the commit, dimmed short hash, **full
  subject line** (never truncate the subject to make room for panels — there
  are no panels), author, relative time.
- Data source: `git log --all --topo-order` with a custom format carrying
  hash, parents, decorations, author, timestamp, subject. Use a record
  separator that cannot appear in subjects. **Compute lane layout yourself
  from parent data.** Do not shell out to `git log --graph` and recolor its
  ASCII art.
- Live refresh: watch or poll `.git` (`HEAD`, `refs/`, `packed-refs`,
  `index`) from a background task and wake the UI through the tui wake
  channel. New agent commits appear without a keypress. Selection stays on
  the same commit across refreshes; if it vanished, select the nearest
  surviving commit.
- Keys: `j`/`k` move, `g`/`G` top/bottom, `Ctrl-d`/`Ctrl-u` half page,
  `/` fuzzy search over subjects (and hashes), `y` copy full hash to
  clipboard, `Enter` open diff, `r` revert, `u` undo last holyGit action,
  `Tab` worktrees, `?` help, `q` quit.

### View 2: Worktrees

- This view must be beautiful. Not a lazygit-style list of dashes. Each
  worktree is a card/lane showing: branch name in its lane color, path,
  ahead/behind vs `main`, dirty file count (staged/unstaged/untracked),
  last commit subject and relative time, and a clear warning marker when
  two worktrees have uncommitted changes in the same files (conflict
  incoming). Sort: main worktree first, then most recently active.
- Data: `git worktree list --porcelain`; per worktree,
  `git -C <path> status --porcelain` and
  `git rev-list --left-right --count main...HEAD`. Handle detached HEAD and
  bare/prunable entries without crashing.
- `Enter` on a worktree jumps to Graph filtered/highlighted to that branch;
  `Esc` clears the filter. The active filter is always visible in the
  status bar.

### Diff

- `Enter` on a commit opens its diff full-screen (`git show`), red/green
  lines, file headers visually distinct, syntax highlighting if
  `pkg/syntax` makes it cheap. `j`/`k` scroll, `Ctrl-d`/`Ctrl-u` half page,
  `Esc`/`q` back to the graph with selection intact.
- Large diffs must not freeze the UI: cap or stream, and say so in the UI
  when truncated.

### Safety (non-negotiable)

- holyGit is read-mostly. The only writes are revert and undo-of-own-action.
- `r` shows a confirmation modal with the exact command
  (`git revert --no-edit <hash>`) before running anything. Merge commits get
  an explicit note that reverting a merge needs `-m 1` and is refused in the
  MVP with a clear message.
- `u` undoes the last action holyGit itself performed (e.g. revert the
  revert) and reports what it did in the status bar. No general undo of
  other tools' work.
- **No `reset --hard`, no force anything, anywhere in the codebase.**
- Reads must never take Git's index lock, and holyGit must keep working
  while agents run Git commands in the same repo concurrently. Prefer
  plumbing commands and `--no-optional-locks` where applicable.
- If Git fails (not a repo, corrupt state, missing binary), show the error
  in the status bar and keep the UI alive. Never crash on repo state.

### Design

- Dark theme, inherit terminal colors where the toolkit allows; one accent
  color per lane from a small fixed palette, stable per branch across
  refreshes. Generous spacing, dim secondary text, bold only for branch
  names and the selected row. Selection must be visible at a glance without
  shouting.
- No emoji as UI icons. Text labels and box-drawing/braille glyphs only,
  and only where they render correctly in Ghostty.
- Respect terminal size: degrade gracefully below ~80 columns (drop author,
  then relative time, never the subject or the graph).

## Architecture guidance

- Keep it small. Expected size: spike ~400–600 lines; MVP ~1,200–2,000 lines
  including tests; polished ~2,500–3,500. If you are far above that, you are
  probably building bloat — stop and justify.
- Suggested modules (adapt to Blood idioms): `git` (subprocess + parsing,
  pure where possible), `graph` (lane layout, pure, heavily tested),
  `model` (app state), `view_graph`, `view_worktrees`, `view_diff`,
  `theme`, `main` (wiring, refresh task). Parsing and layout must be
  testable without a terminal or a real repo.
- All Git interaction goes through one module. No stray subprocess calls in
  view code. Commands are constructed as argv arrays, never shell strings.
- Refresh is debounced; a burst of agent commits must not spawn a process
  storm. Cache parsed history and diff incrementally where cheap, but
  correctness beats cleverness.

## Testing

- Headless UI tests with `tui.TestApp`: lane layout on fixture histories
  (linear, branch+merge, octopus, criss-cross, orphan roots), worktree card
  rendering, search filtering, selection stability across refresh, narrow
  terminal degradation.
- Parser tests on recorded `git log` / `git worktree list` output,
  including subjects with unicode, pipes, and leading/trailing spaces.
- Integration fixtures: script creates throwaway repos under `/tmp`
  (main + two worktrees + a merge + dirty files in both worktrees) and the
  tests run against them. Never test against the maintainer's real repos.
- A test that only asserts "does not crash" is not a test. Assert on
  rendered text or model state.

## Non-goals (do not build, do not suggest without being asked)

Staging UI, commit composer, stash, blame, cherry-pick button (a command
palette entry is a later maybe), push/pull buttons, GitHub/GitLab
integration, PR views, multi-repo tabs, kanban anything, config files beyond
theme choice, Windows support, plugin system, telemetry, accounts.

## Working agreements

- Small, logical commits with conventional-commit subjects
  (`feat:`, `fix:`, `test:`, `docs:`, `chore:`). The maintainer watches this
  repo's graph in holyGit itself; keep history readable.
- Before claiming something works: run it. `blood check`, `blood test`, and
  for UI changes, a headless render or screenshot in the report.
- Reports to the maintainer: what changed, what you verified and how, what
  broke in Blood (with repro path), line count, next step. Short. No
  marketing. During a timeboxed run: check-ins at minute 10/40/60 only, no
  estimates, no questions unless Blood itself is broken.
- README: one-command run instructions for Linux and macOS (Ghostty on both), screenshot or GIF,
  key table, the safety model, and the list of Blood workarounds in use.
- Update this file when decisions change. Stale instructions are bugs.

## v2 polish (worktrees + restored cut features)

- `WorktreeInfo` is Gitunia-grade: path, head, branch, detached, bare, locked (+reason), prunable (+reason), is-main, ahead/behind vs main and upstream (upstream-gone flag), staged/changed/untracked/conflicted counts, dirty_files, last commit subject/time.
- Worktree view is an adaptive 1/2/3-column card grid (never a list): lane-colored left accent strip matching graph lanes, badges `[main] [locked] [prunable] [bare]`, state line `S M ? U`, `↑ ↓`, warning badge for overlapping dirty files.
- Worktree keys: `j/k/h/l` or arrows move, `Enter` filters graph to branch, `y` copies path (OSC 52), `d` remove (confirm; locked refused even with force; branch kept), `p` prune (confirm), `l` lock/unlock, `w` overlapping-file warnings. `o`/cd-wrapper is still cut.
- Graph: branch labels show `[branch ⌂]` when checked out in a linked worktree; a pinned `▸ Uncommitted changes S/M/?` pseudo-row appears when the current worktree is dirty.
- Same-file conflict warnings from `conflicts.blood` (pure, tested); ignored files absent, clean worktrees never warn.
- Search is fuzzy (pure scorer in `fuzzy.blood`: subsequence + contiguity/case/word-boundary bonuses, ranks subject/author/hash/refs). Diff view has a pure keyword/string/comment/number highlighter capped at 500 lines, plain fallback for unknown types. (`pkg/fuzzy` and `pkg/syntax` are not direct deps; implementations are local and pure.)
- Binary name remains `holy`.

## Graph renderer (tournament winner: A orthogonal)

- The graph uses the 2-column-pitch orthogonal renderer: lane N sits at column 2N,
  connectors at 2N+1, with `╭ ╮ ╰ ╯ ├ ┬ ┼` junctions and bold lanes.
- Dot legend: `●` filled = normal commit, `○` hollow = merge commit, color = lane
  and pill color for that row, accent/bold = HEAD commit.
- Branch/tag labels are inline background pills immediately before the subject.
- Merged branch labels are hidden unless live in a worktree; `b` toggles them.
- `--graph=kitty` is only on the tournament B variant (not merged); A is default.

## Graph engine (ported from Gitunia, MIT)

- `graph_core.blood` ports Gitunia's GraphLayoutBuilder, BranchColors (12 name-hashed
  slots with collision avoidance), typed edges (Incoming/Through/Outgoing), label slots
  and GraphSplicer. `graph_render.blood` ports GraphGlyphSet, GraphDiagonals and
  LaneCellBuilder. Attribution: `NOTICE` + MIT headers in ported modules.
- Dot legend: `●` normal, `○` merge, `├` undecorated mid-branch line node,
  `◉` current branch, `◇` local branch; color comes from the branch slot so dot,
  line and pill share the same color. Diagonals `╲ ╱` connect bends.
- `view_graph.blood` is wiring only; old graph.blood renderer removed.
- ASCII fallback and Powerline label caps are cut; glyphs are unicode box/geometry
  or ASCII only.

## Glyph sets

- `--glyphs=unicode` (default, safe), `--glyphs=nf` (Nerd Font: Powerline pill caps
  U+E0B6/U+E0B4, git-branch icon U+F418; dots stay ●/○), `--glyphs=ascii`.
- Env auto-detect when flag absent: `HOLYGIT_GLYPHS=nf` or non-empty `NERD_FONT`.
- Worktree marker stays ASCII `wt`. `--lanes=heavy` opts into heavy lane lines.


## Pixel graph gutter

- Default `--graph=auto`: at startup, query `CSI 16 t` and Kitty graphics; if
  supported, the graph gutter is a Kitty graphics RGBA image (f=32, chunked,
  synchronized output) backed by `pixel_raster.blood`, `pixel_protocol.blood`,
  `pixel_integration.blood`. Unsupported/no tty: silent cell fallback.
- `--graph=cells` forces the cell renderer (byte-identical); `--graph=pixels`
  attempts pixels.
- Geometry: lane N center `(2N+0.5)*cell_w`, row center `(row+0.5)*cell_h`,
  filled dot radius `0.32*cell_h`, hollow merge ring, lines stop at dot edge,
  cubic Bezier forks/merges, colors from branch slots. Image deleted on
  cards/diff/search and on exit.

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
