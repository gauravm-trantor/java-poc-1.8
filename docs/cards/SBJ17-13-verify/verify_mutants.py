"""Verify's own check of SBJ17-13 (source-blind: works on the pipeline files as the artifact).

Runs the card's unchanged AC1, AC2, AC3 checks against:
  - main's workflow files (old) and the PR head's (new): side-by-side, expected FAIL / PASS;
  - Verify's own single-fault mutants of the head's workflow files, each in another job or file than the
    builder's sensitivity cases (which all break ci.yml's maven job), expected FAIL unless marked.
Usage (in a container with mvn, python3-yaml, git): python3 verify_mutants.py /w/main /w/head
"""
import os
import shutil
import subprocess
import sys
import tempfile

import yaml

MAIN, HEAD = sys.argv[1], sys.argv[2]
CHECKS = {"AC1": "AC1-restore-older-cache.py", "AC2": "AC2-save-on-failure.py", "AC3": "AC3-retry-refused-download.py"}


def load(path):
    with open(path, encoding="utf-8") as h:
        data = yaml.safe_load(h)
    if True in data and "on" not in data:
        data["on"] = data.pop(True)
    return data


def save(path, data):
    with open(path, "w", encoding="utf-8") as h:
        yaml.safe_dump(data, h, sort_keys=False)


def copy_of(workflows_from):
    work = tempfile.mkdtemp(prefix="v-")
    shutil.copytree(os.path.join(workflows_from, ".github"), os.path.join(work, ".github"))
    shutil.copytree(os.path.join(HEAD, "scripts", "ci", "SBJ17-13"), os.path.join(work, "scripts", "ci", "SBJ17-13"))
    return work


def run(work, ac):
    r = subprocess.run([sys.executable, os.path.join(work, "scripts", "ci", "SBJ17-13", CHECKS[ac])],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    lines = [l for l in r.stdout.splitlines() if l.startswith(("PASS", "FAIL", "  /", "Runner"))]
    return ("PASS" if r.returncode == 0 else "FAIL"), " / ".join(lines)[:300]


def step_index(steps, action, n=0):
    return [i for i, s in enumerate(steps) if str(s.get("uses", "")).split("@")[0] == action][n]


def edit(file, fn):
    def apply(work):
        p = os.path.join(work, ".github", "workflows", file)
        d = load(p)
        fn(d)
        save(p, d)
    return apply


def m_no_args_repeat(d):
    d["env"].pop("MAVEN_ARGS")


def m_no_restore_reports(d):
    s = d["jobs"]["reports"]["steps"]
    s.pop(step_index(s, "actions/cache/restore"))


def m_no_fail_save_twenty(d):
    s = d["jobs"]["twenty-runs"]["steps"]
    s.pop(step_index(s, "actions/cache/save", 1))


def m_only_partial_key_anyorder(d):
    s = d["jobs"]["any-order"]["steps"]
    w = s[step_index(s, "actions/cache/restore")]["with"]
    w["restore-keys"] = w["restore-keys"].splitlines()[0] + "\n"


def m_short_interval_all(d):
    d["env"]["MAVEN_ARGS"] = d["env"]["MAVEN_ARGS"].replace("interval=10000", "interval=1000")


def m_job_env_override(d):
    d["jobs"]["maven"].setdefault("env", {})["MAVEN_ARGS"] = "-B"


def m_save_ok_always(d):
    s = d["jobs"]["maven"]["steps"]
    s[step_index(s, "actions/cache/save", 1)]["if"] = "always()"


CASES = [
    ("old: main's workflows", MAIN, None, {"AC1": "FAIL", "AC2": "FAIL", "AC3": "FAIL"}),
    ("new: head's workflows", HEAD, None, {"AC1": "PASS", "AC2": "PASS", "AC3": "PASS"}),
    ("V1 repeat-tests.yml loses MAVEN_ARGS", HEAD, edit("repeat-tests.yml", m_no_args_repeat), {"AC3": "FAIL"}),
    ("V2 test-order reports loses its restore", HEAD, edit("test-order.yml", m_no_restore_reports), {"AC1": "FAIL"}),
    ("V3 repeat-tests twenty-runs loses its red-run save", HEAD, edit("repeat-tests.yml", m_no_fail_save_twenty), {"AC2": "FAIL"}),
    ("V4 any-order keeps only the same-poms partial key", HEAD, edit("test-order.yml", m_only_partial_key_anyorder), {"AC1": "FAIL"}),
    ("V5 retries 1 s apart in every file (6 over 21 s)", HEAD,
     lambda w: [edit(f, m_short_interval_all)(w) for f in ("ci.yml", "test-order.yml", "repeat-tests.yml")], {"AC3": "FAIL"}),
    ("V6 ci.yml maven job overrides MAVEN_ARGS at job level", HEAD, edit("ci.yml", m_job_env_override), {"AC3": "FAIL"}),
    ("V7 red-run save runs always(), no guard", HEAD, edit("ci.yml", m_save_ok_always), {"AC2": "FAIL"}),
]

print(subprocess.run(["mvn", "-v"], stdout=subprocess.PIPE, universal_newlines=True).stdout.splitlines()[0])
misses = 0
for label, base, mutate, wants in CASES:
    work = copy_of(base)
    if mutate:
        mutate(work)
    for ac, want in wants.items():
        got, detail = run(work, ac)
        ok = got == want
        misses += not ok
        print("%-8s %s | %s: want %s, got %s | %s" % ("ok" if ok else "SURVIVED" if want == "FAIL" else "MISS",
                                                    label, ac, want, got, detail), flush=True)
    shutil.rmtree(work, ignore_errors=True)
print("verify mutants: %d misses" % misses)
