#!/bin/bash
# AC5 A dependency scan of the workflow app finds none of the critical vulnerabilities the old Spring, Jackson and H2
# had; what remains is the known gap named in docs/cards/SBJ17-15.md.
#
# Card SBJ17-15. On the base (default origin/main) and on HEAD, in clean copies, copies every runtime dependency
# of workflow-app (what the shaded jar is made of) into a folder, and scans each folder with Trivy (image pinned by
# digest). AC5-compare.py then judges the two reports. Not the shaded jar itself: Spring's and H2's jars carry no
# Maven metadata and the shade merges their classes, so Trivy cannot see them there (tried in Test design).
#
# Usage: bash scripts/ci/SBJ17-15/AC5-scan.sh [base-ref] [work-folder]
set -u
base="${1:-origin/main}"
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
work="${2:-${RUNNER_TEMP:-$root/target}/sbj17-15-scan}"
# aquasec/trivy:0.76.2, read on 2026-11-29
trivy="aquasec/trivy@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb"

rm -rf "$work"; mkdir -p "$work/cache"
git -C "$root" worktree prune
for side in old new; do
  ref="$base"; [ "$side" = new ] && ref=HEAD
  git -C "$root" worktree add -q --detach "$work/$side" "$ref" || { echo "FAIL: cannot check out $ref"; exit 1; }
  (cd "$work/$side" && mvn -B -q -pl workflow-app -am package dependency:copy-dependencies -DskipTests \
      -Djacoco.skip=true -DincludeScope=runtime -DoutputDirectory="$work/jars/$side" > "$work/$side-build.log" 2>&1) \
    || { echo "FAIL: cannot build $side"; tail -40 "$work/$side-build.log"; exit 1; }
  ls "$work/jars/$side"/spring-core-*.jar > /dev/null 2>&1 || { echo "FAIL: no spring-core jar to scan on $side"; exit 1; }
  docker run --rm -v "$work/jars/$side:/scan:ro" -v "$work/cache:/root/.cache/trivy" "$trivy" \
    rootfs --quiet --timeout 20m --scanners vuln --severity CRITICAL --format json --output /dev/stdout /scan \
    > "$work/$side.json" 2> "$work/$side-trivy.log" \
    || { echo "FAIL: Trivy could not scan $side"; tail -20 "$work/$side-trivy.log"; exit 1; }
  git -C "$root" worktree remove --force "$work/$side" > /dev/null 2>&1
done
python3 "$here/AC5-compare.py" "$work/old.json" "$work/new.json"
