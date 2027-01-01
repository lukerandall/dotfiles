# Pure-Starlark mounted plugin pack for Board fleet compliance views.
#
# Zero external programs: reads recorded `runs/run/v1` compliance records
# (written by `xray compliance --record` or `board runs record`) directly from
# the board index. Designed to be loaded from a mounted repository via
# `.board/board.json`'s `plugin_paths`.

DEFAULT_PREFIX = "/suites/trew-"

def _refuse(cap, reason, message, hint = None):
    refuse("compliance::" + cap + "::" + reason, message, hint)

def _suite_runs_by_suite(prefix, written_by = "xray/compliance"):
    """Load runs/run/v1 records under /suites whose suite starts with prefix."""
    by_suite = {}
    for row in board.records(type = "runs/run/v1", under = "/suites"):
        body = row.get("body")
        if body == None:
            continue
        suite = body.get("suite") or ""
        if not suite.startswith(prefix):
            continue
        if written_by and (body.get("written_by") or "") != written_by:
            continue
        if suite not in by_suite:
            by_suite[suite] = []
        by_suite[suite].append({
            "path": row["path"],
            "body": body,
        })
    for suite in list(by_suite.keys()):
        by_suite[suite] = sorted(
            by_suite[suite],
            key = lambda item: (item["body"].get("finished") or "", item["path"]),
        )
    return by_suite

def _repo_name(suite, body, prefix):
    versions = body.get("versions") or {}
    repo_path = versions.get("repo") or ""
    if repo_path.startswith("/repos/"):
        return repo_path[len("/repos/"):]
    if suite.startswith(prefix):
        return suite[len(prefix):]
    return suite

def _failing_map(body):
    """Return dict of failing fact id -> optional note for one run record."""
    out = {}
    for item in body.get("results") or []:
        if item.get("outcome") == "fail":
            case_id = item.get("case") or ""
            if case_id:
                out[case_id] = item.get("note") or ""
    return out

def _measure_int(body, key):
    measures = body.get("measures") or {}
    val = measures.get(key)
    return int(val) if val != None else 0

def status(input):
    args = input if input != None else {}
    prefix = args.get("prefix") or DEFAULT_PREFIX
    only_failing = bool(args.get("failing", False))
    by_suite = _suite_runs_by_suite(prefix)

    rows = []
    green = 0
    failing = 0
    total_passed = 0
    total_failed = 0
    total_waived = 0

    for suite in sorted(by_suite.keys()):
        runs = by_suite[suite]
        latest = runs[-1]
        body = latest["body"]
        passed = _measure_int(body, "passed")
        failed = _measure_int(body, "failed")
        waived = _measure_int(body, "waived")
        not_applicable = _measure_int(body, "not_applicable")
        delta_failed = None
        if len(runs) >= 2:
            prev_failed = _measure_int(runs[-2]["body"], "failed")
            delta_failed = failed - prev_failed

        total_passed += passed
        total_failed += failed
        total_waived += waived
        if failed == 0:
            green += 1
        else:
            failing += 1

        if only_failing and failed == 0:
            continue

        versions = body.get("versions") or {}
        rows.append({
            "repo": _repo_name(suite, body, prefix),
            "suite": suite,
            "latest_run": latest["path"],
            "finished": body.get("finished") or "",
            "git_ref": versions.get("git_ref") or "",
            "passed": passed,
            "failed": failed,
            "waived": waived,
            "not_applicable": not_applicable,
            "delta_failed": delta_failed,
            "runs_count": len(runs),
            "failing_facts": sorted(_failing_map(body).keys()),
        })

    rows = sorted(rows, key = lambda r: (-r["failed"], r["repo"]))
    return {
        "prefix": prefix,
        "total_suites": len(by_suite),
        "green": green,
        "failing": failing,
        "total_passed": total_passed,
        "total_failed": total_failed,
        "total_waived": total_waived,
        "repos": rows,
    }

def failures(input):
    args = input if input != None else {}
    prefix = args.get("prefix") or DEFAULT_PREFIX
    by_suite = _suite_runs_by_suite(prefix)

    by_fact = {}
    sample_notes = {}
    for suite in sorted(by_suite.keys()):
        latest = by_suite[suite][-1]
        body = latest["body"]
        repo = _repo_name(suite, body, prefix)
        fails = _failing_map(body)
        for fact_id in fails:
            if fact_id not in by_fact:
                by_fact[fact_id] = []
                sample_notes[fact_id] = fails[fact_id]
            by_fact[fact_id].append(repo)

    facts = []
    for fact_id in by_fact:
        repos = sorted(by_fact[fact_id])
        entry = {
            "fact": fact_id,
            "count": len(repos),
            "repos": repos,
        }
        note = sample_notes.get(fact_id) or ""
        if note:
            entry["sample_note"] = note
        facts.append(entry)

    facts = sorted(facts, key = lambda f: (-f["count"], f["fact"]))
    return {
        "prefix": prefix,
        "suites_scanned": len(by_suite),
        "failing_facts_count": len(facts),
        "facts": facts,
    }

def _normalize_suite(repo_arg):
    raw = repo_arg.strip().rstrip("/")
    if not raw:
        return ""
    if raw.startswith("/suites/"):
        return raw
    if raw.startswith("/repos/"):
        return DEFAULT_PREFIX + raw[len("/repos/"):]
    if raw.startswith("trew-"):
        return "/suites/" + raw
    return DEFAULT_PREFIX + raw

def history(input):
    args = input if input != None else {}
    repo_arg = args.get("repo") or ""
    suite = _normalize_suite(repo_arg)
    if not suite:
        _refuse("history", "empty_repo", "repo must be non-empty", hint = "Pass a repo name such as --repo board")
    limit = int(args.get("limit") or 10)

    runs = []
    for row in board.records(type = "runs/run/v1", under = suite):
        body = row.get("body")
        if body == None:
            continue
        if (body.get("suite") or "") != suite:
            continue
        runs.append({
            "path": row["path"],
            "body": body,
        })
    runs = sorted(runs, key = lambda item: (item["body"].get("finished") or "", item["path"]))

    enriched = []
    prev_fails = None
    for item in runs:
        body = item["body"]
        fails = sorted(_failing_map(body).keys())
        fixed = []
        regressed = []
        if prev_fails != None:
            for f in prev_fails:
                if f not in fails:
                    fixed.append(f)
            for f in fails:
                if f not in prev_fails:
                    regressed.append(f)
        prev_fails = fails
        versions = body.get("versions") or {}
        enriched.append({
            "path": item["path"],
            "finished": body.get("finished") or "",
            "git_ref": versions.get("git_ref") or "",
            "passed": _measure_int(body, "passed"),
            "failed": _measure_int(body, "failed"),
            "waived": _measure_int(body, "waived"),
            "not_applicable": _measure_int(body, "not_applicable"),
            "failing_facts": fails,
            "fixed_since_prev": fixed,
            "regressed_since_prev": regressed,
        })

    recent = list(reversed(enriched))[:limit]
    repo_name = suite[len(DEFAULT_PREFIX):] if suite.startswith(DEFAULT_PREFIX) else suite
    return {
        "repo": repo_name,
        "suite": suite,
        "total_runs": len(enriched),
        "runs": recent,
    }
