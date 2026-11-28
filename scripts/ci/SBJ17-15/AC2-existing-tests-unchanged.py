"""AC2 the existing tests are unchanged (their passing on JDK 8 is the pipeline's maven and ui jobs).

Card SBJ17-15. Compares the branch with its base (default origin/main) and fails when any test file that exists on
the base was changed, removed or renamed: Java and Scala tests under */src/test/, their resources, and the UI's
*.spec.ts files. New test files are allowed (standing answer SA-2: new tests are added beside the old).

Usage: python3 scripts/ci/SBJ17-15/AC2-existing-tests-unchanged.py [base-ref]
"""
import subprocess
import sys


def is_test(path):
    return "/src/test/" in "/" + path or path.endswith(".spec.ts")


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    try:
        out = subprocess.check_output(["git", "diff", "--name-status", "--no-renames", base + "...HEAD"],
                                      universal_newlines=True)
    except subprocess.CalledProcessError:
        print("FAIL: cannot compare with %s (fetch it first, or check out with full history)" % base)
        sys.exit(1)
    touched = []
    for line in out.splitlines():
        status, path = line.split("\t", 1)
        if status[0] != "A" and is_test(path):
            touched.append("%s %s" % (status, path))
    if touched:
        print("FAIL: existing tests changed against %s: %s" % (base, ", ".join(touched)))
        sys.exit(1)
    print("PASS AC2: no existing test file changed against %s" % base)


if __name__ == "__main__":
    main()
