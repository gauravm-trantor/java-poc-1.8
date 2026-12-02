# Shared steps for the acceptance tests of card SBJ17-24 (scope the "unchanged" check).
# Design: docs/cards/SBJ17-24.md, sections Plan and Test design. Sourced by the AC scripts beside it.
#
# Each case makes a throw-away worktree at a commit, makes one deliberate change, commits it,
# copies the check under test into the worktree, and runs the check with that commit as its base.
# The check under test is scripts/ci/repeat-tests/AC4-unchanged.sh of this repository, or the
# file named by UNCHANGED_CHECK (AC6 uses that to run the tests against a weakened copy).
# STOP_AT_FIRST_FAIL=1 ends a test at its first failing case (AC6 sets it, to save time).

TESTS_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$TESTS_DIR/../../../.." && pwd)
HEAD_SHA=$(git -C "$ROOT" rev-parse HEAD)
WORK=$(mktemp -d)
CASES=0
FAILED=0
TEST_NAME=""
SCRATCHES=""

cleanup() {
  for s in $SCRATCHES; do git -C "$ROOT" worktree remove --force "$s" >/dev/null 2>&1; done
  git -C "$ROOT" worktree prune >/dev/null 2>&1
  rm -rf "$WORK"
}
trap cleanup EXIT

start() { TEST_NAME="$1"; echo "$TEST_NAME: check under test: ${UNCHANGED_CHECK:-scripts/ci/repeat-tests/AC4-unchanged.sh}"; }

# scratch <commit>: a fresh worktree at <commit>, in $SCRATCH; the check's base is $SCRATCH_BASE.
scratch() {
  CASES=$((CASES + 1))
  SCRATCH="$WORK/case$CASES"
  git -C "$ROOT" worktree add -q --detach "$SCRATCH" "$1" || { echo "$TEST_NAME: cannot make a worktree at $1"; exit 2; }
  SCRATCHES="$SCRATCHES $SCRATCH"
  SCRATCH_BASE=$(git -C "$SCRATCH" rev-parse HEAD)
}

# commit <message>: commits everything changed in the scratch worktree (index and working tree).
# A case whose edit changed nothing is a broken test, never a pass: it stops the test.
commit() {
  git -C "$SCRATCH" add -A
  if git -C "$SCRATCH" diff --cached --quiet; then echo "$TEST_NAME: the case \"$1\" changed nothing; the test itself is broken"; exit 2; fi
  commit_as "$1"
}

# commit_empty <message>: a commit that changes nothing (a control case).
commit_empty() { commit_as "$1"; }

commit_as() {
  git -C "$SCRATCH" -c user.name=sbj17-24-test -c user.email=sbj17-24-test@invalid -c commit.gpgsign=false \
    commit -q --no-verify --allow-empty -m "SBJ17-24 test case: $1" || { echo "$TEST_NAME: cannot commit the case"; exit 2; }
  git -C "$SCRATCH" reset -q --hard
}

# The check under test, copied into the scratch worktree (left uncommitted, outside every guarded path).
install_check() {
  mkdir -p "$SCRATCH/scripts/ci/repeat-tests" "$SCRATCH/scripts/ci/test-order"
  cp -R "$ROOT/scripts/ci/repeat-tests/." "$SCRATCH/scripts/ci/repeat-tests/"
  cp "$ROOT/scripts/ci/test-order/common.sh" "$SCRATCH/scripts/ci/test-order/common.sh"
  if [ -n "$UNCHANGED_CHECK" ]; then cp "$UNCHANGED_CHECK" "$SCRATCH/scripts/ci/repeat-tests/AC4-unchanged.sh"; fi
}

run_check() {
  install_check
  OUT="$WORK/case$CASES.log"
  (cd "$SCRATCH" && sh scripts/ci/repeat-tests/AC4-unchanged.sh "$SCRATCH_BASE") > "$OUT" 2>&1
  STATUS=$?
}

case_failed() {
  FAILED=$((FAILED + 1))
  echo "  NOT OK: $1"
  echo "  The check said (last 15 lines):"
  tail -n 15 "$OUT" | sed 's/^/    | /'
  if [ "${STOP_AT_FIRST_FAIL:-0}" = 1 ]; then finish; fi
}

# expect_fail <case> <pattern>...: the check must exit non-zero and print every pattern (extended regex).
expect_fail() {
  name="$1"; shift
  run_check
  if [ "$STATUS" -eq 0 ]; then case_failed "$name: the check passed, it must fail"; return; fi
  for p in "$@"; do
    if ! grep -qE -- "$p" "$OUT"; then case_failed "$name: the check failed but did not print /$p/"; return; fi
  done
  echo "  ok: $name (the check failed, as it must)"
}

# expect_pass <case>: the check must exit 0 and print "AC4 passed".
expect_pass() {
  run_check
  if [ "$STATUS" -ne 0 ]; then case_failed "$1: the check failed, it must pass"; return; fi
  if ! grep -q "AC4 passed" "$OUT"; then case_failed "$1: the check exited 0 but did not print \"AC4 passed\""; return; fi
  echo "  ok: $1 (the check passed, as it must)"
}

finish() {
  if [ "$FAILED" -eq 0 ]; then echo "$TEST_NAME passed ($CASES cases)"; exit 0; fi
  echo "$TEST_NAME FAILED: $FAILED of $CASES cases"
  exit 1
}

# append <file> <line>: adds one line at the end of a file in the scratch worktree.
append() { printf '\n%s\n' "$2" >> "$SCRATCH/$1"; }
