#!/bin/sh
# Build deterministic throwaway fixture repos under /tmp/holygit-fixtures.
set -eu
ROOT="${1:-/tmp/holygit-fixtures}"
rm -rf "$ROOT"
mkdir -p "$ROOT"

new_repo() {
    name="$1"
    repo="$ROOT/$name"
    mkdir -p "$repo"
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "fixture@holygit.local"
    git -C "$repo" config user.name "Fixture"
    echo "$repo"
}

commit_file() {
    repo="$1"; msg="$2"; file="$3"; body="$4"
    printf '%s\n' "$body" > "$repo/$file"
    git -C "$repo" add "$file"
    git -C "$repo" commit -q -m "$msg"
}

# linear
r=$(new_repo linear)
i=1
while [ "$i" -le 5 ]; do commit_file "$r" "feat: linear commit $i" "f.txt" "$i"; i=$((i+1)); done

# one merge
r=$(new_repo merge)
commit_file "$r" "docs: base" base.txt base
git -C "$r" checkout -q -b lane/feature
commit_file "$r" "feat: branch work" feature.txt feature
git -C "$r" checkout -q main
commit_file "$r" "feat: main work" main.txt main
git -C "$r" merge -q --no-ff lane/feature -m "merge: feature into main"

# five parallel lanes merging
r=$(new_repo five_parallel)
commit_file "$r" "docs: root" root.txt root
for n in a b c d e; do
    git -C "$r" checkout -q -b "lane/$n" main
    commit_file "$r" "feat: lane $n work" "$n.txt" "$n"
    git -C "$r" checkout -q main
    git -C "$r" merge -q --no-ff "lane/$n" -m "merge: lane/$n"
done

# octopus
r=$(new_repo octopus)
commit_file "$r" "docs: root" root.txt root
for n in a b c d; do
    git -C "$r" checkout -q -b "lane/$n" main
    commit_file "$r" "feat: octopus $n" "$n.txt" "$n"
done
git -C "$r" checkout -q main
commit_file "$r" "(cherry-pick placeholder)" tmp.txt tmp
git -C "$r" merge -q --no-ff lane/a lane/b lane/c lane/d -m "merge: octopus four lanes"

# criss-cross
r=$(new_repo criss_cross)
commit_file "$r" "docs: base" base.txt base
git -C "$r" checkout -q -b lane/a
commit_file "$r" "feat: a1" a.txt a1
git -C "$r" checkout -q main
commit_file "$r" "feat: m1" m.txt m1
git -C "$r" checkout -q lane/a
git -C "$r" merge -q --no-ff main -m "merge: main into a"
git -C "$r" checkout -q main
commit_file "$r" "feat: m2" m2.txt m2
git -C "$r" merge -q --no-ff lane/a -m "merge: a into main"

# long-lived branch
r=$(new_repo long_lived)
commit_file "$r" "docs: base" base.txt base
git -C "$r" checkout -q -b feature/long
i=1
while [ "$i" -le 6 ]; do commit_file "$r" "feat: long $i" "long.txt" "$i"; i=$((i+1)); done
git -C "$r" checkout -q main
i=1
while [ "$i" -le 6 ]; do commit_file "$r" "chore: main $i" "main.txt" "$i"; i=$((i+1)); done
git -C "$r" merge -q --no-ff feature/long -m "merge: long-lived branch"

# big: 2000 commits
r=$(new_repo big)
i=1
while [ "$i" -le 2000 ]; do
    git -C "$r" commit -q --allow-empty -m "chore: commit $i"
    i=$((i+1))
done

echo "fixtures in $ROOT"
