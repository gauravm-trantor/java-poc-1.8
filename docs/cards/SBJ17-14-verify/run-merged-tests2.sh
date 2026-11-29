#!/bin/bash
# mvn -B clean test on the merged state (PR head + current main) on Corretto 8, against its own HBase 2.6.4.
export MSYS_NO_PATHCONV=1
V="C:/Gaurav/Genpact RiskCanvas/POC/java-poc-1.8-programme/.prime/tmp/SBJ17-14/v3"
src="$V/merged-t"; out="$V/merged-tests2"; mkdir -p "$out"
hp() { cygpath -m "$1"; }
MAVEN_IMAGE="maven:3.9.9-amazoncorretto-8@sha256:1f67afafc8ff766a0ba4b0fa389054cf57083ed4a067a3c6a2126e9ddeb927f8"
printf 'services:\n  hbase:\n    container_name: v3-hbase-mt\n    ports: !reset []\n' > "$out/override.yml"
C="-p v3mt -f $(hp "$src/docker/local/docker-compose.yml") -f $(hp "$out/override.yml")"
docker compose -p v3mt -f "$(hp "$src/docker/local/docker-compose.yml")" -f "$(hp "$out/override.yml")" up -d --build hbase > "$out/hbase-up.log" 2>&1
for i in $(seq 1 90); do echo list | docker exec -i v3-hbase-mt hbase shell -n >/dev/null 2>&1 && break; sleep 5; done
ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' v3-hbase-mt)
net=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' v3-hbase-mt)
docker exec v3-hbase-mt hbase version 2>/dev/null | head -1 > "$out/hbase-version.txt"
docker run --rm --network container:v3-hbase-mt -v "$(hp "$src"):/src" -v "v3-m2-new:/root/.m2" -w /src "$MAVEN_IMAGE" \
  mvn -B clean test > "$out/mvn-test.log" 2>&1
echo "mvn exit $?" | tee "$out/exit.txt"
grep -E "Tests run:|BUILD|ERROR\]" "$out/mvn-test.log" | grep -v "Time elapsed" | tail -n 20
docker compose -p v3mt -f "$(hp "$src/docker/local/docker-compose.yml")" -f "$(hp "$out/override.yml")" down -v > /dev/null 2>&1
