#!/bin/sh
# AC6 Each of AC1 to AC4 is shown to fail on a deliberate break (sensitivity check), and the job keeps the
# action pins of ci.yml (card SBJ17-24). Also holds the card's "must hold": no other workflow or job changes,
# and the AC3 twenty-runs job is untouched.
# Usage: AC6-sensitivity.sh [base ref, default origin/main]
#
# The deliberate break: a copy of the check with one of its four parts removed. The check marks each part
# with a line "# part: <name>" before it and "# end part: <name>" after it, names tests (AC1), process (AC2),
# statuses (AC3) and layout (AC4). The copy without a part must still pass a change that changes nothing,
# and the matching acceptance test must fail against it.
. "$(dirname -- "$0")/lib.sh"
start "AC6"

BASE="${1:-origin/main}"
CHECK="$ROOT/scripts/ci/repeat-tests/AC4-unchanged.sh"
WF="$ROOT/.github/workflows"

not_ok() { FAILED=$((FAILED + 1)); echo "  NOT OK: $1"; }

# weaken <part> <out file>: the check without that part.
weaken() {
  awk -v p="$1" '
    $0 ~ ("^[[:space:]]*# part: " p "[[:space:]]*$") { skip = 1; next }
    $0 ~ ("^[[:space:]]*# end part: " p "[[:space:]]*$") { skip = 0; next }
    !skip' "$CHECK" > "$2"
}

for pair in tests:AC1-test-file-changed process:AC2-process-file-changed statuses:AC3-status-changed layout:AC4-layout-changed; do
  part=${pair%%:*}; test=${pair#*:}
  CASES=$((CASES + 1))
  starts=$(grep -cE "^[[:space:]]*# part: $part[[:space:]]*\$" "$CHECK")
  ends=$(grep -cE "^[[:space:]]*# end part: $part[[:space:]]*\$" "$CHECK")
  if [ "$starts" != 1 ] || [ "$ends" != 1 ]; then
    not_ok "the check does not mark its part \"$part\" once (found $starts start and $ends end lines)"; continue
  fi
  weak="$WORK/check-without-$part.sh"
  weaken "$part" "$weak"
  if ! sh -n "$weak"; then not_ok "the check without part \"$part\" is not a valid script"; continue; fi

  # Control: the weakened check still runs and passes a change that changes nothing.
  scratch "$HEAD_SHA"
  commit_empty "no change (control for the check without part $part)"
  UNCHANGED_CHECK="$weak"; run_check; UNCHANGED_CHECK=""
  if [ "$STATUS" -ne 0 ] || ! grep -q "AC4 passed" "$OUT"; then
    not_ok "the check without part \"$part\" does not pass an empty change, so it is broken, not weakened"
    tail -n 10 "$OUT" | sed 's/^/    | /'
    continue
  fi

  log="$WORK/$test-against-weak.log"
  UNCHANGED_CHECK="$weak" STOP_AT_FIRST_FAIL=1 sh "$TESTS_DIR/$test.sh" > "$log" 2>&1
  st=$?
  if [ "$st" -eq 1 ]; then echo "  ok: $test fails against the check without part \"$part\""
  elif [ "$st" -eq 0 ]; then not_ok "$test passes against the check without part \"$part\": it cannot see that break"; tail -n 8 "$log" | sed 's/^/    | /'
  else not_ok "$test stopped with code $st against the check without part \"$part\" (a broken test, not a failure)"; tail -n 8 "$log" | sed 's/^/    | /'
  fi
done

# job_block <file> <job id>: the lines of one job of a workflow file.
job_block() {
  awk -v j="$2" '
    /^jobs:/ { injobs = 1; next }
    injobs && $0 ~ "^  [A-Za-z0-9_-]+:[[:space:]]*$" { on = ($0 ~ ("^  " j ":")) }
    injobs && /^[^ #]/ { injobs = 0; on = 0 }
    on' "$1"
}

# The job keeps ci.yml's action pins: every action the unchanged job uses is pinned exactly as in ci.yml.
CASES=$((CASES + 1))
uses=$(job_block "$WF/repeat-tests.yml" unchanged | sed -n 's/^[[:space:]-]*uses:[[:space:]]*\([^[:space:]]*\).*/\1/p')
if [ -z "$uses" ]; then not_ok "the unchanged job uses no action (cannot read it)"
else
  for u in $uses; do
    if grep -qE "uses:[[:space:]]*$u([[:space:]]|\$)" "$WF/ci.yml"; then echo "  ok: the unchanged job pins $u as ci.yml does"
    else not_ok "the unchanged job uses $u, which ci.yml does not pin"; fi
  done
fi

# Must hold: no other workflow or job changes; the AC3 twenty-runs job is untouched.
CASES=$((CASES + 1))
others=$(git -C "$ROOT" diff --name-only "$BASE"...HEAD -- .github/workflows | grep -v '^\.github/workflows/repeat-tests\.yml$')
if [ -n "$others" ]; then not_ok "other workflow files changed since $BASE: $others"
else echo "  ok: no workflow file other than repeat-tests.yml changed since $BASE"; fi

CASES=$((CASES + 1))
mb=$(git -C "$ROOT" merge-base "$BASE" HEAD)
git -C "$ROOT" show "$mb:.github/workflows/repeat-tests.yml" > "$WORK/repeat-tests-base.yml"
for job in twenty-runs; do
  if [ "$(job_block "$WORK/repeat-tests-base.yml" "$job")" = "$(job_block "$WF/repeat-tests.yml" "$job")" ] \
     && [ -n "$(job_block "$WF/repeat-tests.yml" "$job")" ]; then echo "  ok: job $job unchanged since $BASE"
  else not_ok "job $job changed since $BASE"; fi
done
jobs_base=$(grep -E '^  [A-Za-z0-9_-]+:[[:space:]]*$' "$WORK/repeat-tests-base.yml" | tr -d ' :')
jobs_head=$(grep -E '^  [A-Za-z0-9_-]+:[[:space:]]*$' "$WF/repeat-tests.yml" | tr -d ' :')
if [ "$jobs_base" = "$jobs_head" ]; then echo "  ok: repeat-tests.yml has the same jobs as at $BASE"
else not_ok "repeat-tests.yml's jobs differ from $BASE: before [$jobs_base], after [$jobs_head]"; fi

finish
