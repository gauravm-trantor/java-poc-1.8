"""AC4 Only docker/Dockerfile, the pipeline file, new check scripts and docs/cards change; the existing tests
are unchanged and pass.

This check holds the first half: every path changed since <base> is one of the allowed ones, and no existing
test file is modified, renamed or removed. The second half ("pass") is the maven and ui jobs on the same commit.

Usage: python3 scripts/ci/SBJ17-17/AC4-only-allowed-files.py <base, e.g. origin/main>
"""
import fnmatch
import subprocess
import sys

ALLOWED = ["docker/Dockerfile", ".github/workflows/ci.yml", "scripts/ci/SBJ17-17/*", "docs/cards/*"]
TESTS = ["*/src/test/*", "ui/src/*.spec.ts"]


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    out = subprocess.run(["git", "diff", "--name-status", "%s...HEAD" % base],
                         capture_output=True, text=True, check=True).stdout
    problems = []
    count = 0
    for row in out.splitlines():
        parts = row.split("\t")
        status, paths = parts[0], parts[1:]
        count += 1
        for path in paths:
            if any(fnmatch.fnmatch(path, t) for t in TESTS) and status[0] in "MRD":
                problems.append("existing test %s changed (%s)" % (path, status))
            if not any(fnmatch.fnmatch(path, a) for a in ALLOWED):
                problems.append("%s is outside the allowed paths (%s)" % (path, status))
    for problem in problems:
        print("FAIL: " + problem)
    if problems:
        print("AC4 FAIL: %d problem(s)" % len(problems))
        return 1
    print("AC4 PASS: %d changed path(s) since %s, all allowed, no existing test touched" % (count, base))
    return 0


if __name__ == "__main__":
    sys.exit(main())
