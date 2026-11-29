#!/bin/bash
# AC4 and AC5 against a mutant of the merged state (new side), main 1ad5f0f as the old side.
V="C:/Gaurav/Genpact RiskCanvas/POC/java-poc-1.8-programme/.prime/tmp/SBJ17-14/v3"
git() {
  local a=() x
  for x in "$@"; do case "$x" in /[a-zA-Z]/*) x=$(cygpath -m "$x");; esac; a+=("$x"); done
  command git "${a[@]}"
}
export -f git
export SBS_OUT="$V/sens/mut45-out" OLD_REF=1ad5f0f985611e597615617f506fa92978569624 NEW_REF=HEAD
cd "$V/mut" || exit 2
bash scripts/ci/SBJ17-14/AC4-report-side-by-side.sh; echo "AC4 exit $?"
sh scripts/ci/SBJ17-14/AC5-table-layout.sh; echo "AC5 exit $?"
