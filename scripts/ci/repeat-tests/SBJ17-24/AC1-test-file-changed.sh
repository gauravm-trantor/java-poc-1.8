#!/bin/sh
# AC1 The check still fails when an existing test file under any */src/test/* is changed or removed (card SBJ17-24).
# Usage: AC1-test-file-changed.sh
. "$(dirname -- "$0")/lib.sh"
start "AC1"

scratch "$HEAD_SHA"
append common/src/test/java/com/example/salesbatch/common/HBaseTablesTest.java "// SBJ17-24 AC1: an edit to an existing test"
commit "edit an existing test file in common"
expect_fail "an existing test file in common edited" "AC4 FAILED" "HBaseTablesTest\.java"

scratch "$HEAD_SHA"
git -C "$SCRATCH" rm -q workflow-app/src/test/java/com/example/salesbatch/workflow/StatusRepairTest.java
commit "remove an existing test file in workflow-app"
expect_fail "an existing test file in workflow-app removed" "AC4 FAILED" "StatusRepairTest\.java"

scratch "$HEAD_SHA"
append spark-job/src/test/resources/hbase-site.xml "<!-- SBJ17-24 AC1: an edit to a test resource -->"
commit "edit an existing test resource in spark-job"
expect_fail "an existing test resource in spark-job edited" "AC4 FAILED" "spark-job/src/test/resources/hbase-site\.xml"

finish
