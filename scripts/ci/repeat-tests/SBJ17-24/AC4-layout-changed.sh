#!/bin/sh
# AC4 The check still fails when the HBase table layout changes (table names, column families, split points),
# judged from what the code creates, not from whether a file under common/src/main changed (card SBJ17-24).
# Usage: AC4-layout-changed.sh
#
# What the check must print (the contract of the design, docs/cards/SBJ17-24.md, Plan):
#   a layout change:                    "AC4 FAILED: the HBase layout differs"
#   a second file that calls getAdmin(): a line starting "AC4 FAILED" that names getAdmin
. "$(dirname -- "$0")/lib.sh"
start "AC4"

COMMON=common/src/main/java/com/example/salesbatch/common
LAYOUT="AC4 FAILED: the HBase layout differs"

scratch "$HEAD_SHA"
sed -i 's/"batch_audit"/"batch_audit_v2"/' "$SCRATCH/$COMMON/SalesSchema.java"
commit "rename a table"
expect_fail "a table renamed" "$LAYOUT"

scratch "$HEAD_SHA"
sed -i 's/AGG_CF = Bytes.toBytes("a")/AGG_CF = Bytes.toBytes("b")/' "$SCRATCH/$COMMON/SalesSchema.java"
commit "rename a column family"
expect_fail "a column family renamed" "$LAYOUT"

scratch "$HEAD_SHA"
sed -i 's/SALT_BUCKETS = 10;/SALT_BUCKETS = 12;/' "$SCRATCH/$COMMON/SalesSchema.java"
commit "change the number of split points"
expect_fail "the number of split points changed" "$LAYOUT"

scratch "$HEAD_SHA"
sed -i 's/String.valueOf(i))/String.valueOf(i + 1))/' "$SCRATCH/$COMMON/HBaseTables.java"
commit "change the split point values, same number"
expect_fail "the split point values changed, same number" "$LAYOUT"

scratch "$HEAD_SHA"
sed -i '/create(admin, SalesSchema.AUDIT_TABLE/a\            create(admin, "sales_extra", SalesSchema.AGG_CF, null);' "$SCRATCH/$COMMON/HBaseTables.java"
commit "add a fourth table"
expect_fail "a fourth table added" "$LAYOUT"

scratch "$HEAD_SHA"
append "$COMMON/HBaseSalesRepository.java" 'final class Sbj1724SecondAdmin { static void touch(Connection c) throws IOException { c.getAdmin().close(); } }'
commit "call getAdmin() from a second file"
expect_fail "getAdmin() called from a second file" "AC4 FAILED.*getAdmin"

# Judged from what the code creates: the same layout, written differently, is not a layout change.
scratch "$HEAD_SHA"
sed -i 's/SALT_BUCKETS = 10;/SALT_BUCKETS = 5 + 5;/' "$SCRATCH/$COMMON/SalesSchema.java"
sed -i 's/String.valueOf(i))/Integer.toString(i))/' "$SCRATCH/$COMMON/HBaseTables.java"
commit "the same layout written differently"
expect_pass "the same layout written differently"

finish
