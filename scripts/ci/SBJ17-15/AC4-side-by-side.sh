#!/bin/bash
# AC4 The BPMN file is unchanged, and a side-by-side run of the approval process (approve, reject, Spark failure)
# gives the same steps, statuses and outcomes on the old build (the base, default origin/main) and the new (HEAD).
#
# Card SBJ17-15. Both builds run on the same JDK (the one on the PATH; JDK 8 in the pipeline), in clean copies made
# with git worktree, so the harness never enters the app's own test tree. The harness (sbs/SbsHarness.java) starts
# the real WorkflowServer with the in-memory test fakes and drives every input of sbs/make-inputs.sh through upload,
# approve and reject, plus a JSON start; each input that the job cannot read ends FAILED, which is the Spark failure
# path. It runs twice per build: default settings, and a Hindi locale with the Asia/Kolkata time zone.
#
# Fails on any difference in a process run (files upload-*, json-start-approve, and every report the runs wrote).
# Differences in the request-shape cases (error bodies of the HTTP layer) are printed for the known-differences
# ledger in docs/cards/SBJ17-15.md and do not fail: they are not steps, statuses or outcomes of the process.
#
# Usage: bash scripts/ci/SBJ17-15/AC4-side-by-side.sh [base-ref] [work-folder]
set -u
base="${1:-origin/main}"
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
work="${2:-${RUNNER_TEMP:-$root/target}/sbj17-15-sbs}"
bpmn="workflow-app/src/main/resources/processes"
fail=0

echo "== BPMN unchanged against $base"
if git -C "$root" diff --quiet "$base" HEAD -- "$bpmn"; then
  echo "same: $bpmn"
else
  git -C "$root" diff --stat "$base" HEAD -- "$bpmn"
  echo "FAIL: the BPMN differs from $base"
  fail=1
fi

rm -rf "$work"; mkdir -p "$work"
git -C "$root" worktree prune
git -C "$root" worktree add -q --detach "$work/old" "$base" || { echo "FAIL: cannot check out $base"; exit 1; }
git -C "$root" worktree add -q --detach "$work/new" HEAD || { echo "FAIL: cannot check out HEAD"; exit 1; }
bash "$here/sbs/make-inputs.sh" "$root" "$work/inputs" > /dev/null

envs=("default|" "hi-IN-tz|-Duser.language=hi -Duser.country=IN -Duser.timezone=Asia/Kolkata")
for side in old new; do
  dest="$work/$side/workflow-app/src/test/java/com/example/salesbatch/workflow"
  cp "$here/sbs/SbsHarness.java" "$dest/"
  for e in "${envs[@]}"; do
    name="${e%%|*}"; flags="${e#*|}"
    out="$work/out/$side/$name"
    (cd "$work/$side" && JAVA_TOOL_OPTIONS="$flags" mvn -B -q -pl workflow-app -am test -Dtest=SbsHarness \
        -DfailIfNoTests=false -Dsurefire.failIfNoSpecifiedTests=false -Djacoco.skip=true \
        -Dsbs.out="$out" -Dsbs.inputs="$work/inputs" > "$work/$side-$name.log" 2>&1)
    code=$?
    count=$(ls "$out" 2>/dev/null | wc -l)
    echo "$side $name: exit $code, $count cases"
    if [ "$code" -ne 0 ] || [ "$count" -lt 30 ]; then
      echo "FAIL: the harness did not run on $side ($name); last lines of its log:"
      tail -40 "$work/$side-$name.log"
      fail=1
    fi
  done
done

for e in "${envs[@]}"; do
  name="${e%%|*}"
  o="$work/out/old/$name"; n="$work/out/new/$name"
  echo "== $name: process runs and reports"
  runs=0
  for f in "$o"/upload-*.txt "$o"/json-start-approve.txt; do
    [ -e "$f" ] || continue
    runs=$((runs + 1))
    if ! diff -u "$f" "$n/$(basename "$f")"; then
      echo "FAIL: process run $(basename "$f" .txt) differs"
      fail=1
    fi
  done
  if ! diff -r -u "$o-reports" "$n-reports"; then
    echo "FAIL: the reports differ"
    fail=1
  fi
  echo "$runs process runs compared, reports: $(find "$o-reports" -type f | wc -l) files"
  echo "== $name: request-shape cases (ledger, not failing)"
  for f in "$o"/*.txt; do
    case "$(basename "$f")" in upload-*|json-start-approve.txt) continue ;; esac
    if ! cmp -s "$f" "$n/$(basename "$f")"; then
      echo "-- differs: $(basename "$f" .txt)"
      diff "$f" "$n/$(basename "$f")" | sed 's/^/   /'
    fi
  done
done

git -C "$root" worktree remove --force "$work/old" > /dev/null 2>&1
git -C "$root" worktree remove --force "$work/new" > /dev/null 2>&1
if [ "$fail" -ne 0 ]; then
  echo "FAIL AC4"
  exit 1
fi
echo "PASS AC4: BPMN unchanged, every process run and report the same on $base and HEAD"
