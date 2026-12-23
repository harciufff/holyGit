#!/bin/sh
# Creates a throwaway Bloodline fixture repo: main + two worktrees + merge + dirty files.
# Portable POSIX sh; uses /tmp only.
set -eu
ROOT="${1:-/tmp/bloodline-fixture}"
rm -rf "$ROOT" "$ROOT-wt-a" "$ROOT-wt-b"
mkdir -p "$ROOT"
cd "$ROOT"
git init -q -b main
git config user.email "fixture@bloodline.local"
git config user.name "Fixture"
printf 'one\n' > a.txt
git add a.txt
git commit -q -m "docs: initial commit"
git checkout -q -b lane/a
printf 'a\n' >> a.txt
printf 'new\n' > b.txt
git add -A
git commit -q -m "feat: lane a work | with pipe and ünïcode"
git checkout -q main
printf 'm\n' > m.txt
git add -A
git commit -q -m "chore: main change"
git merge -q --no-ff lane/a -m "feat: merge lane/a into main"
git worktree add -q -b lane/b "$ROOT-wt-a" main
printf 'dirty-a\n' > "$ROOT-wt-a/dirty.txt"
git worktree add -q -b lane/c "$ROOT-wt-b" main
printf 'dirty-main\n' > "$ROOT/dirty-main.txt"
echo "$ROOT"
