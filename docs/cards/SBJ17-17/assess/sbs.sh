#!/bin/sh
# SBJ17-17 Assess side-by-side: docker/Dockerfile as on main (tag) against the same file with the base pinned by digest.
# Usage: sh sbs.sh <folder holding old/ and new/>   Writes summary.txt there.
set -u
D="$1"; OUT="$D/summary.txt"; : > "$OUT"
say() { echo "$*" | tee -a "$OUT"; }
say "tag resolves to: $(docker buildx imagetools inspect eclipse-temurin:8-jre-jammy --format '{{json .Manifest.Digest}}')"
docker pull -q eclipse-temurin:8-jre-jammy >/dev/null
docker pull -q eclipse-temurin:8-jre-jammy@sha256:06b3cb77202baa40a5765d5459ef585f77031b3434ecf454d99f6c5790b35275 >/dev/null
say "base image id by tag:    $(docker image inspect -f '{{.Id}}' eclipse-temurin:8-jre-jammy)"
say "base image id by digest: $(docker image inspect -f '{{.Id}}' eclipse-temurin:8-jre-jammy@sha256:06b3cb77202baa40a5765d5459ef585f77031b3434ecf454d99f6c5790b35275)"
for v in old new; do
  docker build --no-cache -q -t sbj17-17-$v "$D/$v" > "$D/build-$v.log" 2>&1; say "build $v exit $?"
done
for v in old new; do
  docker image inspect -f '{{range .RootFS.Layers}}{{println .}}{{end}}' sbj17-17-$v | head -n "$(docker image inspect -f '{{len .RootFS.Layers}}' eclipse-temurin:8-jre-jammy)" > "$D/base-layers-$v.txt"
  docker run --rm sbj17-17-$v sh -c 'java -version 2>&1; spark-submit --version 2>&1 | grep -i "version 2"; cat /etc/os-release | grep VERSION=; find /opt/spark/jars /conf /opt/spark/conf -type f | sort | xargs md5sum' > "$D/run-$v.txt" 2>&1
done
if cmp -s "$D/base-layers-old.txt" "$D/base-layers-new.txt"; then say "base layers: identical ($(wc -l < "$D/base-layers-old.txt") layers)"; else say "base layers: DIFFER"; fi
if cmp -s "$D/run-old.txt" "$D/run-new.txt"; then say "java, spark, os version and $(grep -c /  "$D/run-old.txt") file checksums: identical"; else say "runtime contents: DIFFER"; diff "$D/run-old.txt" "$D/run-new.txt" | head -20 | tee -a "$OUT"; fi
head -4 "$D/run-new.txt" | tee -a "$OUT"
