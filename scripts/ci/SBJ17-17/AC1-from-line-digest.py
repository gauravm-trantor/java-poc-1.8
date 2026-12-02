"""AC1 The FROM line of docker/Dockerfile names the base image by its sha256 digest, the tag
eclipse-temurin:8-jre-jammy kept on that line.

Usage: python3 scripts/ci/SBJ17-17/AC1-from-line-digest.py [Dockerfile]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pin  # noqa: E402


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else None
    line = pin.from_line(path)
    if line is None:
        print("AC1 FAIL: no FROM line in %s" % (path or pin.DOCKERFILE))
        return 1
    if not pin.PINNED.match(line):
        print("AC1 FAIL: FROM line is '%s', expected 'FROM eclipse-temurin:8-jre-jammy@sha256:<64 hex>'" % line)
        return 1
    print("AC1 PASS: %s" % line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
