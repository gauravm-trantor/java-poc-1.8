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
DIGEST = "sha256:06a8d63a1eadcea9d40af631e1a1ae98a89610d1c077f768f80a39fd37a9db12"
READ_ON = "2026-12-02"

PINNED = re.compile(r"^FROM\s+eclipse-temurin:8-jre-jammy@(?P<digest>sha256:[0-9a-f]{64})(\s|$)")


def from_line(path=None):
    """The first FROM line of the Dockerfile, as text, or None."""
    with open(path or DOCKERFILE, encoding="utf-8") as handle:
        for line in handle:
            if line.strip().upper().startswith("FROM"):
                return line.rstrip("\r\n")
    return None
