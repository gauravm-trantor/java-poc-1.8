"""AC1 Spring is the newest open-source 5.3.x, Jackson the newest 2.18.x, H2 2.2.224; Activiti 5.22.0 and Jetty 9.4.44 kept.

Card SBJ17-15. Reads what Maven resolves for workflow-app (every scope), not the pom's words, so a framework pulled
in by Activiti at another version fails too. "Newest" is read from Maven Central's metadata on the day the check runs.
H2 is held to 2.2.224, the newest H2 that loads on Java 8 (the person's answer SBJ17-Q32, item 1).

Usage: python3 scripts/ci/SBJ17-15/AC1-versions.py [dependency-list-file]
Without a file it runs mvn dependency:list itself (needs mvn on the PATH).
"""
import os
import re
import subprocess
import sys
import urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
CENTRAL = "https://repo1.maven.org/maven2/"
H2 = "2.2.224"
ACTIVITI = "5.22.0"
JETTY = "9.4.44.v20210927"


def fail(lines):
    for line in lines:
        print("FAIL: " + line)
    sys.exit(1)


def newest(path, prefix):
    with urllib.request.urlopen(CENTRAL + path + "/maven-metadata.xml", timeout=60) as response:
        text = response.read().decode("utf-8")
    found = [v for v in re.findall(r"<version>([^<]+)</version>", text) if re.match(re.escape(prefix) + r"\d+$", v)]
    if not found:
        fail(["no %s* version of %s on Maven Central" % (prefix, path)])
    return max(found, key=lambda v: int(v[len(prefix):]))


def dependency_list():
    out = os.path.join(ROOT, "workflow-app", "target", "sbj17-15-deps.txt")
    subprocess.check_call(["mvn", "-B", "-q", "-pl", "workflow-app", "-am", "dependency:list",
                           "-DoutputFile=target/sbj17-15-deps.txt", "-DoutputAbsoluteArtifactFilename=false"],
                          cwd=ROOT)
    return out


def resolved(path):
    """(group, artifact, version) for every line group:artifact:type[:classifier]:version:scope."""
    deps = []
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            line = line.strip().split(" ")[0]
            parts = line.split(":")
            if len(parts) in (5, 6) and re.match(r"^[A-Za-z0-9_.-]+$", parts[0]):
                deps.append((parts[0], parts[1], parts[-2]))
    return deps


def main():
    deps = resolved(sys.argv[1] if len(sys.argv) > 1 else dependency_list())
    if not deps:
        fail(["the dependency list is empty"])
    spring = newest("org/springframework/spring-core", "5.3.")
    jackson = newest("com/fasterxml/jackson/core/jackson-databind", "2.18.")
    print("Newest on Maven Central: Spring %s, Jackson %s; H2 held to %s" % (spring, jackson, H2))
    wrong, seen = [], set()
    for group, artifact, version in deps:
        name = "%s:%s:%s" % (group, artifact, version)
        if group == "org.springframework":
            seen.add("spring")
            if version != spring:
                wrong.append("%s, want %s" % (name, spring))
        elif group.startswith("com.fasterxml.jackson"):
            seen.add("jackson")
            # jackson-annotations has fewer patch releases than the rest of 2.18; the bom names its own.
            ok = version.startswith("2.18.") if artifact == "jackson-annotations" else version == jackson
            if not ok:
                wrong.append("%s, want %s" % (name, jackson))
        elif group == "com.h2database":
            seen.add("h2")
            if version != H2:
                wrong.append("%s, want %s" % (name, H2))
        elif group == "org.activiti":
            seen.add("activiti")
            if version != ACTIVITI:
                wrong.append("%s, want %s (kept)" % (name, ACTIVITI))
        elif group == "org.eclipse.jetty":
            seen.add("jetty")
            if version != JETTY:
                wrong.append("%s, want %s (kept)" % (name, JETTY))
    missing = {"spring", "jackson", "h2", "activiti", "jetty"} - seen
    if missing:
        wrong.append("not in workflow-app's dependencies at all: " + ", ".join(sorted(missing)))
    if wrong:
        fail(wrong)
    print("PASS AC1: %d resolved artifacts; Spring %s, Jackson %s, H2 %s, Activiti %s, Jetty %s"
          % (len(deps), spring, jackson, H2, ACTIVITI, JETTY))


if __name__ == "__main__":
    main()
