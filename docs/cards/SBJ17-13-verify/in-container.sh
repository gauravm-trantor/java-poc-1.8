#!/bin/sh
# Run inside maven:3.9.9-eclipse-temurin-17 with the scratch folder at /w (read-only use of the clones).
set -e
apt-get update -qq >/dev/null && apt-get install -y -qq python3-yaml git >/dev/null
git config --global safe.directory '*'
cp -r /w/main /tmp/main && cp -r /w/head /tmp/head
echo "##### Verify's own: old against new, and mutants (Maven 3.9.9, the environment axis)"
python3 /w/verify_mutants.py /tmp/main /tmp/head || true
echo "##### The builder's recipe, rerun on a fresh copy: scripts/ci/SBJ17-13/sensitivity.py"
cd /tmp/head && python3 scripts/ci/SBJ17-13/sensitivity.py || true
