#!/bin/sh
# AC2 The check still fails when the BPMN process file (workflow-app/src/main/resources/processes) changes (card SBJ17-24).
# Usage: AC2-process-file-changed.sh
. "$(dirname -- "$0")/lib.sh"
start "AC2"

BPMN=workflow-app/src/main/resources/processes/sales-batch.bpmn20.xml

scratch "$HEAD_SHA"
append "$BPMN" "<!-- SBJ17-24 AC2: an edit to the process file -->"
commit "edit the process file"
expect_fail "the process file edited" "AC4 FAILED" "process file"

scratch "$HEAD_SHA"
git -C "$SCRATCH" mv "$BPMN" workflow-app/src/main/resources/sales-batch.bpmn20.xml
commit "move the process file out of its folder"
expect_fail "the process file moved out of its folder" "AC4 FAILED" "process file"

finish
