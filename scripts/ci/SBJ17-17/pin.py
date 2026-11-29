"""The base image pin of card SBJ17-17, read on the day of pinning, and a reader for the Dockerfile's FROM line.

Design: docs/cards/SBJ17-17.md, section Plan. Python 3, standard library only.
"""
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
DOCKERFILE = os.path.join(ROOT, "docker", "Dockerfile")

# Name, tag, multi-platform index digest, and the day the digest was read from the registry.
NAME = "eclipse-temurin"
TAG = "8-jre-jammy"
DIGEST = "sha256:06b3cb77202baa40a5765d5459ef585f77031b3434ecf454d99f6c5790b35275"
READ_ON = "2026-11-29"

PINNED = re.compile(r"^FROM\s+eclipse-temurin:8-jre-jammy@(?P<digest>sha256:[0-9a-f]{64})(\s|$)")


def from_line(path=None):
    """The first FROM line of the Dockerfile, as text, or None."""
    with open(path or DOCKERFILE, encoding="utf-8") as handle:
        for line in handle:
            if line.strip().upper().startswith("FROM"):
                return line.rstrip("\r\n")
    return None
