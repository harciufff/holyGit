#!/bin/sh
# Portable POSIX sh pty smoke test for holyGit.
# Usage: scripts/smoke.sh [path-to-binary]   (default: ./holy)
#
# Creates a throwaway git repo under /tmp, launches the TUI inside a
# pseudo-terminal, commits a new empty commit from a second process, waits,
# sends 'q', and asserts that the app exited 0 and that the new commit's
# subject appeared in the pty output without pressing R (live refresh).
set -u

BIN="${1:-./holy}"

skip() {
    echo "SKIP: $*"
    exit 0
}

fail() {
    echo "FAIL: $*"
    FAILED=1
}

case "$BIN" in
    /*) ;;
    *) BIN="$(pwd)/$BIN" ;;
esac

if [ ! -x "$BIN" ]; then
    echo "FAIL: binary not found or not executable: $BIN"
    exit 1
fi

command -v git >/dev/null 2>&1 || skip "git not available"
command -v script >/dev/null 2>&1 || skip "script(1) not available"

REPO="/tmp/holygit-smoke-$$"
OUT="/tmp/holygit-smoke-out-$$.txt"
rm -rf "$REPO" "$OUT"
mkdir -p "$REPO"

git -C "$REPO" init -q -b main || { echo "FAIL: could not init fixture repo"; rm -rf "$REPO" "$OUT"; exit 1; }
git -C "$REPO" config user.email "smoke@holygit.local"
git -C "$REPO" config user.name "Smoke"
printf 'one\n' > "$REPO/a.txt"
git -C "$REPO" add a.txt
git -C "$REPO" commit -q -m "docs: initial smoke commit"

commit_pid=""
cleanup() {
    if [ -n "$commit_pid" ]; then
        kill "$commit_pid" 2>/dev/null || true
    fi
    rm -rf "$REPO" "$OUT"
}
trap cleanup EXIT INT TERM

# Second process: land a new commit while the TUI is running.
(
    sleep 2
    git -C "$REPO" commit --allow-empty -q -m "feat: external commit smoke"
) &
commit_pid=$!

# Launch the TUI in a pty; send 'q' after ~5s so the app has time to see the
# external commit through live refresh.
if script --version >/dev/null 2>&1; then
    # util-linux / GNU script (Linux)
    ( sleep 5; printf 'q' ) | \
        script -q -c "cd '$REPO' && TERM=xterm-256color COLUMNS=120 LINES=30 '$BIN' '$REPO'" "$OUT" \
        >/dev/null 2>&1
    rc=$?
else
    # BSD/macOS script
    ( sleep 5; printf 'q' ) | \
        script -q "$OUT" sh -c "cd '$REPO' && TERM=xterm-256color COLUMNS=120 LINES=30 '$BIN' '$REPO'" \
        >/dev/null 2>&1
    rc=$?
fi

wait "$commit_pid" 2>/dev/null
commit_pid=""

FAILED=0

if [ "$rc" -eq 0 ]; then
    echo "PASS: exit code 0"
else
    fail "exit code was $rc (expected 0)"
fi

if [ -f "$OUT" ] && grep -q "feat: external commit smoke" "$OUT"; then
    echo "PASS: new commit subject appeared in pty output (live refresh)"
else
    fail "new commit subject 'feat: external commit smoke' not found in pty output (live refresh missing or too slow)"
    if [ -f "$OUT" ]; then
        echo "--- last 40 lines of pty output ---"
        tail -n 40 "$OUT" | tr -d '\000-\010\013\014\016-\037'
        echo "--- end pty output ---"
    fi
fi

if [ "$FAILED" -eq 0 ]; then
    echo "SMOKE PASS"
    exit 0
else
    echo "SMOKE FAIL"
    exit 1
fi
