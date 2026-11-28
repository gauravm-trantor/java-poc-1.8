# Verify SBJ17-14: compare the two sides of the sweep. Usage: python compare.py <out-dir>
# Per environment and input: upload reply, first status, /data/raw, /data/agg, approve reply, final status,
# second-approve reply, and the report file. Masks process ids and timestamps only.
import os, re, sys, json, collections
old, new = sys.argv[1], sys.argv[2]
mask_res = [(re.compile(r'"processInstanceId"\s*:\s*"[^"]*"'), '"processInstanceId":"<id>"'),
            (re.compile(r'"(id|processInstanceId|runId)"\s*:\s*"?[0-9a-f-]{1,40}"?'), r'"\1":"<id>"'),
            (re.compile(r'\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?(Z|[+-]\d\d:?\d\d)?'), '<ts>'),
            (re.compile(r'"(startedAt|finishedAt|updatedAt|createdAt|approvedAt|time|timestamp)"\s*:\s*\d+'), r'"\1":<ts>'),
            (re.compile(r'/batches/[0-9a-f-]+'), '/batches/<id>')]
def norm(t):
    for r, s in mask_res: t = r.sub(s, t)
    return t
def read(p):
    if not os.path.exists(p): return None
    return open(p, "rb").read()
kinds = ["upload", "status1", "raw", "agg", "approve", "status2", "approve-again"]
groups = collections.defaultdict(list); total = 0; same_inputs = 0; checked = 0
envs = sorted(d for d in os.listdir(old) if os.path.isdir(os.path.join(old, d)))
lines = []
for env in envs:
    eo, en = os.path.join(old, env), os.path.join(new, env)
    names = sorted({f.rsplit(".", 1)[0] for f in os.listdir(eo) if f.endswith(".date")} |
                   {f.rsplit(".", 1)[0] for f in os.listdir(en) if f.endswith(".date")})
    for api in sorted(f for f in os.listdir(eo) if f.startswith("api-")):
        checked += 1
        a, b = read(os.path.join(eo, api)), read(os.path.join(en, api))
        if norm((a or b"").decode("utf-8", "replace")) != norm((b or b"").decode("utf-8", "replace")):
            groups["api " + api].append((env, a, b))
    for n in names:
        total += 1; diff = False
        for k in kinds:
            a, b = read(os.path.join(eo, f"{n}.{k}")), read(os.path.join(en, f"{n}.{k}"))
            if a is None and b is None: continue
            ta = norm((a or b"<missing>").decode("utf-8", "replace")); tb = norm((b or b"<missing>").decode("utf-8", "replace"))
            if k in ("raw", "agg") and ta != tb:
                # also order-insensitive
                try:
                    ja, jb = json.loads(ta.rsplit("\nHTTP", 1)[0]), json.loads(tb.rsplit("\nHTTP", 1)[0])
                    if isinstance(ja, list) and isinstance(jb, list) and sorted(map(json.dumps, ja)) == sorted(map(json.dumps, jb)):
                        groups[f"{k} order only"].append((env + "/" + n, a, b)); diff = True; continue
                except Exception: pass
            if ta != tb:
                groups[k].append((env + "/" + n, a, b)); diff = True
        date = (read(os.path.join(eo, n + ".date")) or b"").decode().strip()
        ra, rb = read(os.path.join(eo, "reports", f"report-{date}.csv")), read(os.path.join(en, "reports", f"report-{date}.csv"))
        if ra != rb:
            groups["report bytes"].append((env + "/" + n, ra, rb)); diff = True
        lines.append(f"{env}/{n}: {'DIFF' if diff else 'same'} report={'none' if ra is None else len(ra)}B")
        if not diff: same_inputs += 1
print(f"runs (environment x input): {total}, identical: {same_inputs}, differing: {total - same_inputs}; API error-path probes: {checked}")
for k, v in groups.items():
    print(f"\nGROUP {k}: {len(v)} case(s), e.g. {v[0][0]}")
    a, b = v[0][1], v[0][2]
    print("  old:", (a or b"<missing>")[:400]); print("  new:", (b or b"<missing>")[:400])
    print("  all:", ", ".join(x[0] for x in v))
print("\n" + "\n".join(lines))
