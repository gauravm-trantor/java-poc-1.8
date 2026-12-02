#!/usr/bin/env bash
# AC3 The pipeline builds docker/Dockerfile on every pull request to main and runs java -version in it;
# a failed pull or build fails the job.
# --pull fetches the base image every time, so a base that cannot be pulled fails here, not later.
# One retry, so a single network blip on the Spark download is not read as a broken base.
# Usage: bash scripts/ci/SBJ17-17/AC3-image-builds.sh [context folder, default docker]
set -u
context="${1:-docker}"
image="salesbatch-runtime:ci"

for attempt in 1 2; do
  if docker build --pull -t "$image" "$context"; then
    built=yes
    break
  fi
  built=no
  echo "build attempt $attempt failed"
done
if [ "$built" != yes ]; then
  echo "AC3 FAIL: docker build of $context failed twice"
  exit 1
fi

if ! docker run --rm "$image" java -version; then
  echo "AC3 FAIL: java -version did not run in $image"
  exit 1
fi
echo "AC3 PASS: $context builds and java -version runs in it"
