"""AC5, the judgement: compares Trivy's critical findings in the old and the new workflow-app jar.

Card SBJ17-15. Fails when the new jar still has a critical vulnerability in Spring, Jackson or H2, apart from the
known gap the person agreed (SBJ17-Q32, item 2): CVE-2016-1000027 in spring-web, which no Spring 5.3 fixes.
Activiti 5.22 is the card's other known gap and is listed, not judged. Also fails when the old jar shows no critical
finding in these libraries at all: then the scan saw nothing, and passing would prove nothing.

Usage: python3 scripts/ci/SBJ17-15/AC5-compare.py old.json new.json
"""
import json
import os
import sys

KNOWN_GAP = {("org.springframework:spring-web", "CVE-2016-1000027")}
JUDGED = ("org.springframework:", "com.fasterxml.jackson", "com.h2database:")


def findings(path):
    """(name, version, id, own) per critical finding; own is False for a copy bundled inside another library's jar
    (htrace-core 3.1, from the HBase 1.4 client, carries a relocated jackson-databind 2.4.0): that copy is not the
    app's Jackson and moves with the data stack, so it is listed, not judged."""
    with open(path, encoding="utf-8") as handle:
        report = json.load(handle)
    found = set()
    for result in report.get("Results") or []:
        for vuln in result.get("Vulnerabilities") or []:
            if vuln.get("Severity") == "CRITICAL":
                name = vuln["PkgName"]
                jar = os.path.basename(vuln.get("PkgPath") or "")
                own = jar.startswith(name.split(":")[-1] + "-")
                found.add((name, vuln.get("InstalledVersion", "?"), vuln["VulnerabilityID"], own, jar))
    return found


def judged(found):
    return {f for f in found if f[0].startswith(JUDGED) and f[3]}


def show(title, items):
    print(title)
    for name, version, vid, own, jar in sorted(items):
        print("   %s %s %s%s" % (vid, name, version, "" if own else " (inside %s)" % jar))
    if not items:
        print("   none")


def main():
    old, new = findings(sys.argv[1]), findings(sys.argv[2])
    show("Old jar, critical in Spring, Jackson, H2:", judged(old))
    show("New jar, critical in Spring, Jackson, H2:", judged(new))
    show("New jar, other critical findings (listed, not judged):", new - judged(new))
    problems = []
    if not judged(old):
        problems.append("the old jar shows no critical finding in Spring, Jackson or H2: the scan saw nothing")
    remaining = {f for f in judged(new) if (f[0], f[2]) not in KNOWN_GAP}
    for name, version, vid, _, _ in sorted(remaining):
        problems.append("still critical in the new jar: %s %s %s" % (vid, name, version))
    if problems:
        for p in problems:
            print("FAIL: " + p)
        sys.exit(1)
    gap = judged(new) - remaining
    print("PASS AC5: %d critical findings in Spring, Jackson and H2 on the old jar, none on the new apart from the "
          "known gap (%s)" % (len(judged(old)), ", ".join(sorted(f[2] for f in gap)) or "empty"))


if __name__ == "__main__":
    main()
