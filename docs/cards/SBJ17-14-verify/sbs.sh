#!/bin/bash
# Verify SBJ17-14: one side of the side-by-side sweep. Usage: sbs.sh <side> <src-dir> <out-dir> <inputs-dir>
# Builds the side in Corretto 8 Maven, its runtime image, its own HBase (no published ports), then for each
# environment runs WorkflowServer in the side's runtime image (spark.master=local[*]) and drives every input
# through the public HTTP API: upload, status, /data/raw, /data/agg, approve, status, report.
set -u
export MSYS_NO_PATHCONV=1
side=$1 src=$2 out=$3 inputs=$4
MAVEN_IMAGE="maven:3.9.9-amazoncorretto-8@sha256:1f67afafc8ff766a0ba4b0fa389054cf57083ed4a067a3c6a2126e9ddeb927f8"
hp() { cygpath -m "$1"; }
log() { echo "[$side $(date -u +%H:%M:%S)] $*" | tee -a "$out/progress.log"; }
hbase="v3-hbase-$side" app="v3-app-$side" proj="v3sbs-$side"
mkdir -p "$out"
cleanup() {
  docker rm -f "$app" >/dev/null 2>&1
  docker compose -p "$proj" -f "$(hp "$src/docker/local/docker-compose.yml")" -f "$(hp "$out/override.yml")" down -v >/dev/null 2>&1
}
trap cleanup EXIT

log "sha $(git -C "$src" rev-parse HEAD)"
git -C "$src" rev-parse HEAD > "$out/sha.txt"
log build
docker run --rm -v "$(hp "$src"):/src" -v "v3-m2-$side:/root/.m2" -w /src "$MAVEN_IMAGE" mvn -B -q -DskipTests package > "$out/build.log" 2>&1 || { log "build failed"; exit 1; }
log image
docker build -q -t "v3-runtime-$side" "$(hp "$src/docker")" > "$out/image.log" 2>&1 || { log "image failed"; exit 1; }
log hbase
printf 'services:\n  hbase:\n    container_name: %s\n    ports: !reset []\n' "$hbase" > "$out/override.yml"
docker compose -p "$proj" -f "$(hp "$src/docker/local/docker-compose.yml")" -f "$(hp "$out/override.yml")" up -d --build hbase > "$out/hbase-up.log" 2>&1 || { log "hbase failed"; exit 1; }
for i in $(seq 1 90); do echo list | docker exec -i "$hbase" hbase shell -n >/dev/null 2>&1 && break; sleep 5; done
hbase_ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$hbase")
network=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' "$hbase")
docker exec "$hbase" hbase version 2>/dev/null | head -1 > "$out/hbase-version.txt"

api() { docker exec "$app" curl -s -w '\nHTTP %{http_code}\n' "$@"; }
wait_for() { # id, wanted, tries
  for i in $(seq 1 "$3"); do
    b=$(docker exec "$app" curl -s "http://localhost:8080/batches/$1")
    case "$b" in *"\"$2\""*|*'"FAILED"'*|*'"REJECTED"'*) echo "$b"; return 0;; esac
    sleep 3
  done
  echo "TIMEOUT $b"
}

env_index=0
for envspec in "default||UTC" "ar|-Duser.language=ar -Duser.country=SA|UTC" "hi|-Duser.language=hi -Duser.country=IN|Asia/Kolkata" "latin1|-Dfile.encoding=ISO-8859-1|UTC"; do
  env_index=$((env_index + 1))
  ename=${envspec%%|*}; rest=${envspec#*|}; jto=${rest%%|*}; tz=${rest#*|}
  d="$out/$ename"; mkdir -p "$d/reports"
  log "env $ename: app"
  docker rm -f "$app" >/dev/null 2>&1
  docker run -d --name "$app" --network "$network" --add-host "host.docker.internal:$hbase_ip" -e "JAVA_TOOL_OPTIONS=$jto" \
    -v "$(hp "$src"):/work" -v "$(hp "$d/reports"):/reports" -v "$(hp "$inputs"):/inputs:ro" -w /work "v3-runtime-$side" \
    java -Duser.timezone=$tz -Dserver.port=8080 -Dspark.master='local[*]' -Dspark.hbase.site= \
      -Dspark.job.jar=/work/spark-job/target/spark-job-1.0.0-SNAPSHOT.jar -Dreport.dir=/reports \
      -cp /conf:/work/workflow-app/target/workflow-app.jar com.example.salesbatch.workflow.WorkflowServer > /dev/null
  for i in $(seq 1 60); do docker exec "$app" curl -s -o /dev/null http://localhost:8080/ && break; sleep 2; done
  [ "$env_index" = 1 ] && { docker exec "$app" spark-submit --version 2>&1 | grep -m1 'version' > "$out/spark-version.txt"; docker exec "$app" java -version 2>&1 | head -1 > "$out/java-version.txt"; }
  # API sweep: callers' error paths
  api -X POST -H 'Content-Type: application/json' -d '{"csvPath":"/inputs/one-row.csv","businessDate":"2030-01-01"}' http://localhost:8080/batches > "$d/api-bad-date.txt"
  api -X POST -H 'Content-Type: application/json' -d '{"csvPath":"/inputs/nope.csv","businessDate":"20300101"}' http://localhost:8080/batches > "$d/api-missing-path.txt"
  api -F "file=@/inputs/zero-byte.csv" -F "businessDate=20300101" http://localhost:8080/batches/upload > "$d/api-zero-byte.txt"
  api http://localhost:8080/batches/does-not-exist > "$d/api-unknown-id.txt"
  api -X POST "http://localhost:8080/batches/does-not-exist/approve?approved=true&approver=v" > "$d/api-approve-unknown.txt"
  api "http://localhost:8080/data/raw?date=bad" > "$d/api-raw-bad-date.txt"
  api "http://localhost:8080/data/agg?date=20991231" > "$d/api-agg-empty.txt"
  n=0
  for f in "$inputs"/*.csv; do
    name=$(basename "$f" .csv); [ "$name" = zero-byte ] && continue
    n=$((n + 1)); date=$(printf '20%02d%02d%02d' $((30 + env_index)) $(( (n - 1) / 28 + 1 )) $(( (n - 1) % 28 + 1 )))
    echo "$date" > "$d/$name.date"
    up=$(api -F "file=@/inputs/$name.csv" -F "businessDate=$date" http://localhost:8080/batches/upload)
    echo "$up" > "$d/$name.upload"
    id=$(printf '%s' "$up" | sed -n 's/.*"processInstanceId" *: *"\([^"]*\)".*/\1/p')
    [ -n "$id" ] || { log "$ename $name: no id"; continue; }
    wait_for "$id" WAITING_APPROVAL 100 > "$d/$name.status1"
    api "http://localhost:8080/data/raw?date=$date" > "$d/$name.raw"
    api "http://localhost:8080/data/agg?date=$date" > "$d/$name.agg"
    if grep -q WAITING_APPROVAL "$d/$name.status1"; then
      if [ "$name" = one-row ]; then decision=false; else decision=true; fi
      api -X POST "http://localhost:8080/batches/$id/approve?approved=$decision&approver=v" > "$d/$name.approve"
      wait_for "$id" COMPLETED 40 > "$d/$name.status2"
      api -X POST "http://localhost:8080/batches/$id/approve?approved=true&approver=v" > "$d/$name.approve-again"
    fi
    log "$ename $name ($date): $(head -c 160 "$d/$name.status1" | tr '\n' ' ')"
  done
  docker logs "$app" > "$d/app.log" 2>&1
done
log done
