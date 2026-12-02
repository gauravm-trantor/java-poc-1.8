#!/bin/sh
# Side-by-side of the pipeline's results: main (CI 46172281083) against the PR head (CI 46175246387).
D="$(dirname "$0")"
for f in main head; do
  grep -oE "Tests run: [0-9]+, Failures: [0-9]+, Errors: [0-9]+, Skipped: [0-9]+, Time elapsed: [^ ]+ s -+ in [A-Za-z0-9_.]+" "$D/ci-$f.log" \
    | sed -E 's/Time elapsed: [^ ]+ s //' | sort > "$D/classes-$f.txt"
  echo "$f: $(wc -l < "$D/classes-$f.txt") test classes"
done
diff "$D/classes-main.txt" "$D/classes-head.txt" && echo "SAME per-class results"
