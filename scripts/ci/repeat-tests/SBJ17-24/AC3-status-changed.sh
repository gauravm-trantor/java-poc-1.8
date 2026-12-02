#!/bin/sh
# AC3 The check still fails when the set of run statuses (QUEUED, RUNNING, WAITING_APPROVAL, COMPLETED,
# REJECTED, FAILED) changes (card SBJ17-24).
# Usage: AC3-status-changed.sh
. "$(dirname -- "$0")/lib.sh"
start "AC3"

DELEGATES=workflow-app/src/main/java/com/example/salesbatch/workflow/delegate
SERVICE=workflow-app/src/main/java/com/example/salesbatch/workflow/service

scratch "$HEAD_SHA"
sed -i 's/"QUEUED"/"QUEUED_FOR_RUN"/' "$SCRATCH/$DELEGATES/AuditStartListener.java"
commit "rename a status in a delegate"
expect_fail "a status renamed in a delegate" "AC4 FAILED" "run statuses differ"

scratch "$HEAD_SHA"
append "$SERVICE/BatchService.java" 'final class Sbj1724NewStatus { static final String PAUSED = "PAUSED"; }'
commit "add a status in the service"
expect_fail "a status added in the service" "AC4 FAILED" "run statuses differ"

finish
