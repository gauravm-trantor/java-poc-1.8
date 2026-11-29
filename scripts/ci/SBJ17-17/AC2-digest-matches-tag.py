"""AC2 The digest is the one the tag pointed to on the day of pinning: the pipeline confirms it with the registry
on this card's pull request, and the pinned image reports the same Java version as today's.

Passes only when:
- the FROM line's digest is the one in pin.py (read on the day of pinning);
- and, unless --offline: the registry says eclipse-temurin:8-jre-jammy is still that digest
  (docker buildx imagetools inspect, the multi-platform index digest), and the image pulled by the tag and the
  image pulled by the pin have the same image id and print the same java -version.
A network or registry failure is a failure of the check, not a pass.

Usage: python3 scripts/ci/SBJ17-17/AC2-digest-matches-tag.py [--offline] [Dockerfile]
"""
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pin  # noqa: E402


def run(*args):
    return subprocess.run(list(args), capture_output=True, text=True, check=True)


def registry_digest(ref):
    out = run("docker", "buildx", "imagetools", "inspect", ref, "--format", "{{json .Manifest}}").stdout
    return json.loads(out)["digest"]


def image_id_and_java(ref):
    run("docker", "pull", "--quiet", ref)
    image_id = run("docker", "image", "inspect", "--format", "{{.Id}}", ref).stdout.strip()
    java = run("docker", "run", "--rm", ref, "java", "-version")
    return image_id, (java.stdout + java.stderr).strip()


def main():
    args = [a for a in sys.argv[1:] if a != "--offline"]
    offline = "--offline" in sys.argv[1:]
    problems = []

    line = pin.from_line(args[0] if args else None)
    match = pin.PINNED.match(line or "")
    if not match:
        problems.append("FROM line is '%s', not eclipse-temurin:8-jre-jammy@sha256:<digest>" % line)
    elif match.group("digest") != pin.DIGEST:
        problems.append("FROM digest is %s, but on %s the tag pointed to %s"
                        % (match.group("digest"), pin.READ_ON, pin.DIGEST))

    tagged = "docker.io/library/%s:%s" % (pin.NAME, pin.TAG)
    pinned = "%s@%s" % (tagged, pin.DIGEST)
    if not offline:
        try:
            got = registry_digest(tagged)
            if got != pin.DIGEST:
                problems.append("the registry says %s is %s, pin.py says %s" % (tagged, got, pin.DIGEST))
        except Exception as error:
            problems.append("could not read %s from the registry: %s" % (tagged, error))
        try:
            tag_id, tag_java = image_id_and_java(tagged)
            pin_id, pin_java = image_id_and_java(pinned)
            print("by tag: %s\n%s\nby pin: %s\n%s" % (tag_id, tag_java, pin_id, pin_java))
            if tag_id != pin_id:
                problems.append("image by tag %s and by pin %s differ" % (tag_id, pin_id))
            if tag_java != pin_java:
                problems.append("java -version differs between the image by tag and by pin")
        except Exception as error:
            problems.append("could not pull or run the base image: %s" % error)

    for problem in problems:
        print("FAIL: " + problem)
    if problems:
        print("AC2 FAIL: %d problem(s)" % len(problems))
        return 1
    print("AC2 PASS: FROM digest is %s, read on %s%s" % (pin.DIGEST, pin.READ_ON,
          " (offline)" if offline else "; the registry agrees and both images print the same java -version"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
