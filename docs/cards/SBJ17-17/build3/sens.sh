#!/usr/bin/env bash
# Sensitivity of card SBJ17-17's checks: each must fail on a Dockerfile that breaks its criterion.
# Run from the repository root: bash docs/cards/SBJ17-17/test-design/sens.sh <scratch folder>
# AC1 and AC2 run offline against copies of docker/Dockerfile with the FROM line changed.
# AC3 runs against a copy of the docker folder whose base image does not exist.
# AC4 runs against a scratch commit that touches an existing test and a file outside the allowed paths.
set -u
out="${1:?scratch folder}"
mkdir -p "$out"
S=scripts/ci/SBJ17-17
D=sha256:06a8d63a1eadcea9d40af631e1a1ae98a89610d1c077f768f80a39fd37a9db12

# Replace the first FROM line, wherever it is (after the pin a comment line sits above it).
variant() { sed "0,/^FROM /s|^FROM .*|$2|" docker/Dockerfile > "$out/Dockerfile.$1"; }
variant tag   "FROM eclipse-temurin:8-jre-jammy"
variant good  "FROM eclipse-temurin:8-jre-jammy@$D"
variant wrong "FROM eclipse-temurin:8-jre-jammy@sha256:1111111111111111111111111111111111111111111111111111111111111111"
variant notag "FROM eclipse-temurin@$D"
variant other "FROM eclipse-temurin:17-jre-jammy@$D"

expect() { # name, expected (pass|fail), command...
  name=$1; want=$2; shift 2
  "$@" > "$out/$name.log" 2>&1; code=$?
  got=pass; [ $code -ne 0 ] && got=fail
  verdict=OK; [ "$got" != "$want" ] && verdict=WRONG
  echo "$verdict $name: expected $want, got $got (exit $code): $(tail -1 "$out/$name.log")"
}

for v in tag notag other; do
  expect "AC1-$v" fail python3 $S/AC1-from-line-digest.py "$out/Dockerfile.$v"
done
# A well-formed but wrong digest is AC1's shape and AC2's fault: AC1 passes it, AC2 must fail it.
expect AC1-wrong pass python3 $S/AC1-from-line-digest.py "$out/Dockerfile.wrong"
for v in tag wrong notag other; do
  expect "AC2-$v" fail python3 $S/AC2-digest-matches-tag.py --offline "$out/Dockerfile.$v"
done
expect AC1-good pass python3 $S/AC1-from-line-digest.py "$out/Dockerfile.good"
expect AC2-good pass python3 $S/AC2-digest-matches-tag.py --offline "$out/Dockerfile.good"

if [ "${SKIP_DOCKER:-}" != 1 ]; then
  rm -rf "$out/ctx-missing" && cp -r docker "$out/ctx-missing"
  sed -i '0,/^FROM /s|^FROM .*|FROM eclipse-temurin:8-jre-jammy@sha256:1111111111111111111111111111111111111111111111111111111111111111|' "$out/ctx-missing/Dockerfile"
  expect AC3-missing-base fail bash $S/AC3-image-builds.sh "$out/ctx-missing"
fi

# AC4 on a throwaway worktree: one commit touching an existing test and a pom.
rm -rf "$out/ac4wt"; git worktree add -q --detach "$out/ac4wt" HEAD
test_file=$(git ls-files '*/src/test/*.java' | head -1)
echo "// sensitivity" >> "$out/ac4wt/$test_file"
echo "<!-- sensitivity -->" >> "$out/ac4wt/pom.xml"
git -C "$out/ac4wt" -c user.name=sens -c user.email=sens@localhost commit -qam sensitivity
expect AC4-test-and-pom fail bash -c "cd '$out/ac4wt' && python3 $S/AC4-only-allowed-files.py origin/main"
expect AC4-this-branch pass python3 $S/AC4-only-allowed-files.py origin/main
git worktree remove --force "$out/ac4wt"
