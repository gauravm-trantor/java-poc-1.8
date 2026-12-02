#!/bin/sh
# AC5 The check passes on a change to other code under common/src/main or spark-job/src/main (card SBJ17-24).
# The card names SBJ17-14's pull request 8 as the proof. SBJ17-14 reverted that change (40390ca), so,
# as the person chose (question SBJ17-Q37, item 1), this test applies the same change itself:
# fixtures/sbj17-14-at-264d341.patch is the diff of SBJ17-14's commit 264d341 from its base 067222d,
# for pom.xml, spark-job/pom.xml, common/src/main and spark-job/src/main. It is applied to 1ad5f0f, main as it
# was when the old check rejected that change (Repeat tests run 46200726993). The new check must pass it.
# Usage: AC5-other-code-changes.sh
. "$(dirname -- "$0")/lib.sh"
start "AC5"

COMMON=common/src/main/java/com/example/salesbatch/common
SPARK=spark-job/src/main/scala/com/example/salesbatch/spark
MAIN_WHEN_REJECTED=1ad5f0f

scratch "$HEAD_SHA"
append "$COMMON/HBaseSalesRepository.java" '// SBJ17-24 AC5: a comment-only edit'
append "$COMMON/HBaseSalesRepository.java" 'final class Sbj1724Helper { static int one() { return 1; } }'
append "$SPARK/SalesAggregator.scala" 'object Sbj1724Helper { def one: Int = 1 } // SBJ17-24 AC5'
commit "plain edits to the data and Spark code"
expect_pass "plain edits to the data and Spark code"

scratch "$MAIN_WHEN_REJECTED"
git -C "$SCRATCH" apply --cached "$TESTS_DIR/fixtures/sbj17-14-at-264d341.patch" \
  || { echo "AC5: the SBJ17-14 patch does not apply to $MAIN_WHEN_REJECTED; the test itself is broken"; exit 2; }
# Applied to the index only (byte for byte, whatever the line endings of the working tree), so it is
# committed as it stands, without "git add" bringing the working tree back.
commit_as "SBJ17-14's deprecated HBase call swap and HBase 2.6 poms (264d341)"
expect_pass "SBJ17-14's deprecated HBase call swap (264d341) on main as it was then"

finish
