#!/bin/sh
# SBJ17-17 Build side-by-side after the re-pin of 2026-12-02 (SBJ17-Q38): docker/ as on main (tag) against docker/ with the base pinned by digest.
# Same steps as ../assess/sbs.sh, with the new digest and the two folders given separately.
# Usage: sh sbs.sh <old docker folder> <new docker folder> <output folder>   Writes summary.txt in the output folder.
set -u
OLD="$1"; NEW="$2"; D="$3"; OUT="$D/summary.txt"; mkdir -p "$D"; : > "$OUT"
PIN=eclipse-temurin:8-jre-jammy@sha256:06a8d63a1eadcea9d40af631e1a1ae98a89610d1c077f768f80a39fd37a9db12
say() { echo "$*" | tee -a "$OUT"; }
say "tag resolves to: $(docker buildx imagetools inspect eclipse-temurin:8-jre-jammy --format '{{json .Manifest.Digest}}')"
docker pull -q eclipse-temurin:8-jre-jammy >/dev/null
docker pull -q "$PIN" >/dev/null
say "base image id by tag:    $(docker image inspect -f '{{.Id}}' eclipse-temurin:8-jre-jammy)"
say "base image id by digest: $(docker image inspect -f '{{.Id}}' "$PIN")"
docker build --no-cache -q -t sbj17-17-old "$OLD" > "$D/build-old.log" 2>&1; say "build old exit $?"
docker build --no-cache -q -t sbj17-17-new "$NEW" > "$D/build-new.log" 2>&1; say "build new exit $?"
for v in old new; do
  docker image inspect -f '{{range .RootFS.Layers}}{{println .}}{{end}}' sbj17-17-$v | head -n "$(docker image inspect -f '{{len .RootFS.Layers}}' eclipse-temurin:8-jre-jammy)" > "$D/base-layers-$v.txt"
  docker run --rm sbj17-17-$v sh -c 'java -version 2>&1; spark-submit --version 2>&1 | grep -i "version 2"; cat /etc/os-release | grep VERSION=; find /opt/spark/jars /conf /opt/spark/conf -type f | sort | xargs md5sum' > "$D/run-$v.txt" 2>&1
done
if cmp -s "$D/base-layers-old.txt" "$D/base-layers-new.txt"; then say "base layers: identical ($(wc -l < "$D/base-layers-old.txt") layers)"; else say "base layers: DIFFER"; fi
if cmp -s "$D/run-old.txt" "$D/run-new.txt"; then say "java, spark, os version and $(grep -c /  "$D/run-old.txt") file checksums: identical"; else say "runtime contents: DIFFER"; diff "$D/run-old.txt" "$D/run-new.txt" | head -20 | tee -a "$OUT"; fi
head -4 "$D/run-new.txt" | tee -a "$OUT"
