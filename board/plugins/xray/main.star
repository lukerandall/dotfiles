# Repo xray and pull-based trew compliance plugin for Board.
#
# Installed via dotfiles at ~/.config/board/plugins/xray/ so every board can
# inspect mounted repositories without modifying them.

STACK_MANIFESTS = {
    "Cargo.toml": "rust",
    "package.json": "javascript",
    "tsconfig.json": "typescript",
    "pyproject.toml": "python",
    "requirements.txt": "python",
    "go.mod": "go",
    "Package.swift": "swift",
    "Gemfile": "ruby",
    "mix.exs": "elixir",
    "Makefile": "make",
    "justfile": "just",
    "mise.toml": "mise",
    "flake.nix": "nix",
    "Dockerfile": "docker",
}

AGENT_DOCS = [
    "AGENTS.md",
    "CLAUDE.md",
    "README.md",
    "CONTRIBUTING.md",
    "ARCHITECTURE.md",
]

PACKAGE_ROOTS = ["crates", "packages", "apps", "services", "libs"]

PACKAGE_MARKERS = ["Cargo.toml", "package.json", "pyproject.toml", "go.mod", "Package.swift"]

DONE_STATUSES = ["done", "closed", "dropped", "cancelled"]

def _refuse(cap, reason, message, hint = None, fields = None):
    refuse("xray::" + cap + "::" + reason, message, hint, fields = fields)

def _clean_path(path):
    trimmed = path.rstrip("/")
    return trimmed if trimmed else "/"

def _mounts_map():
    """Map of every mounted repository's logical path -> pointer row."""
    found = {}
    for row in board.records(type = "board/mount/v1"):
        if row["body"] == None:
            found[row["path"]] = row
    return found

def _mount_commits(under):
    """Map of mount path -> pinned commit SHA discovered from lightweight typed records across mounts."""
    prefix = "" if under == "/" else under
    commits = {}
    for rec_type in ["rules/rule/v2", "rules/rule/v1", "workflow/workflow/v1"]:
        for row in board.records(type = rec_type):
            repo = row.get("repo")
            if not repo or repo == "worktree":
                continue
            p = row["path"]
            if prefix and not p.startswith(prefix + "/"):
                continue
            rest = p[len(prefix) + 1:] if prefix else p[1:]
            seg = rest.split("/", 1)[0]
            if seg:
                owner = (prefix + "/" + seg) if prefix else ("/" + seg)
                if owner not in commits:
                    commits[owner] = repo
    return commits

def _mount_info(path, mounts = None, commits = None):
    """Resolve mount metadata for `path` using pointer index + board.locate."""
    if mounts == None:
        mounts = _mounts_map()
    if path not in mounts:
        return None
    loc, _ = board.locate(path + "/_", missing = True)
    if loc == None or loc.get("mounts", 0) == 0:
        return None
    commit = loc.get("commit")
    if commit == None:
        parent = path.rpartition("/")[0] or "/"
        commit = commits.get(path) if commits != None else _mount_commits(parent).get(path)
    return {
        "path": path,
        "repo": loc["repository"],
        "commit": commit,
    }

def _bulk_fleet_index(under, mount_paths):
    """Collect CI workflows, skills, and package directories across all mounts in 7 bulk queries."""
    prefix = "" if under == "/" else under
    by_mount = {
        p: {"ci_workflows": [], "skills": [], "packages": {}, "stacks": {}}
        for p in mount_paths
    }

    def _owner(entry_path):
        rest = entry_path[len(prefix) + 1:] if prefix else entry_path[1:]
        seg = rest.split("/", 1)[0]
        owner = (prefix + "/" + seg) if prefix else ("/" + seg)
        return owner if owner in by_mount else None

    for e in board.entries(glob = prefix + "/*/.github/workflows/*"):
        p = e["path"]
        if not (p.endswith(".yml") or p.endswith(".yaml")):
            continue
        owner = _owner(p)
        if owner != None and len(p[len(owner) + 1:].split("/")) == 3:
            by_mount[owner]["ci_workflows"].append(p)

    for e in board.entries(glob = prefix + "/*SKILL.md"):
        p = e["path"]
        if not p.endswith("/SKILL.md"):
            continue
        owner = _owner(p)
        if owner != None:
            by_mount[owner]["skills"].append(p)

    for marker in PACKAGE_MARKERS:
        for e in board.entries(glob = prefix + "/*/*/*/" + marker):
            p = e["path"]
            owner = _owner(p)
            if owner == None:
                continue
            parts = p[len(owner) + 1:].split("/")
            if len(parts) == 3 and parts[0] in PACKAGE_ROOTS:
                by_mount[owner]["packages"][parts[0] + "/" + parts[1]] = True
                if marker in STACK_MANIFESTS:
                    by_mount[owner]["stacks"][STACK_MANIFESTS[marker]] = True

    return by_mount

def _scan_tree(mount_path):
    """Inspect indexed entries under `mount_path` for stacks, packages, CI, docs, and skills."""
    prefix = mount_path + "/"
    entries = board.entries(under = mount_path, recursive = True)
    stacks = {}
    manifests = []
    top_dirs = {}
    packages = {}
    ci_workflows = []
    docs = []
    skills = []
    file_count = 0

    for entry in entries:
        p = entry["path"]
        if not p.startswith(prefix):
            continue
        rel = p[len(prefix):]
        if not rel:
            continue
        file_count += 1
        parts = rel.split("/")
        if len(parts) == 1:
            if rel in STACK_MANIFESTS:
                manifests.append(rel)
                stacks[STACK_MANIFESTS[rel]] = True
            if rel in AGENT_DOCS:
                docs.append(p)
        else:
            top = parts[0]
            top_dirs[top] = True
            if top in PACKAGE_ROOTS and len(parts) >= 3:
                packages[top + "/" + parts[1]] = True
            if top == ".github" and len(parts) == 3 and parts[1] == "workflows":
                if parts[2].endswith(".yml") or parts[2].endswith(".yaml"):
                    ci_workflows.append(p)
            if parts[-1] == "SKILL.md":
                skills.append(p)

    return {
        "files": file_count,
        "stacks": sorted(stacks.keys()),
        "manifests": sorted(manifests),
        "top_dirs": sorted(top_dirs.keys()),
        "packages": sorted(packages.keys()),
        "ci_workflows": sorted(ci_workflows),
        "docs": sorted(docs),
        "skills": sorted(skills),
    }

def _enabled_caps():
    return board.capabilities()

def _effective_workflow(path, caps):
    if "workflow.resolve" not in caps:
        return None
    out, err = board.call("workflow.resolve", {"for": path})
    if err != None or out == None:
        return None
    return {
        "workflow": out.get("workflow"),
        "source_layer": out.get("source_layer"),
        "overridden": out.get("overridden"),
        "title": out.get("title"),
        "steps": out.get("steps", []),
    }

def _effective_rules(path, docs, caps):
    if "rules.for-path" not in caps:
        return []
    probe = docs[0] if docs else path + "/README.md"
    out, err = board.call("rules.for-path", {"path": probe})
    if err != None or out == None:
        return []
    return [{
        "rule": r["rule"],
        "kind": r.get("kind"),
        "summary": r.get("summary") or r.get("requirement"),
    } for r in out.get("rules", [])]

def _refs_summary(path):
    """Collect open tasks, recent decisions, and runs referencing `path`."""
    refs = board.refs(path)
    inbound = [r["path"] for r in refs.get("to", []) if r.get("path") != None]
    if not inbound:
        return {"open_tasks": [], "decisions": [], "runs": []}

    open_tasks = []
    decisions = []
    runs = []
    seen = {}
    unique_paths = []
    for src in inbound:
        if src not in seen:
            seen[src] = True
            unique_paths.append(src)

    # Fetch inbound records in one batched query.
    rows = board.records(paths = unique_paths)
    for row in rows:
        rtype = row["type"] or ""
        body = row["body"] or {}
        if rtype.startswith("tasks/task/"):
            status = body.get("status", "open")
            if status not in DONE_STATUSES:
                open_tasks.append({
                    "path": row["path"],
                    "title": body.get("title") or row["path"].rpartition("/")[2],
                    "status": status,
                })
        elif rtype.startswith("plans/decision/"):
            decisions.append({
                "path": row["path"],
                "decision": body.get("decision") or body.get("summary") or "",
            })
        elif rtype == "runs/run/v1":
            runs.append({
                "path": row["path"],
                "suite": body.get("suite"),
                "started": body.get("started"),
                "summary": body.get("summary"),
                "measures": body.get("measures"),
            })

    runs = sorted(runs, key = lambda r: r.get("started") or "", reverse = True)[:5]
    decisions = sorted(decisions, key = lambda d: d["path"], reverse = True)[:10]
    open_tasks = sorted(open_tasks, key = lambda t: t["path"])
    return {
        "open_tasks": open_tasks,
        "decisions": decisions,
        "runs": runs,
    }

def _latest_trew_runs(path):
    """Find latest runs/run/v1 whose versions.repo matches `path`."""
    name = path.rpartition("/")[2]
    matches = []
    for row in board.records(
        type = "runs/run/v1",
        under = "/suites/trew-" + name,
        fields = ["suite", "started", "finished", "summary", "measures", "versions"],
    ):
        body = row["body"] or {}
        matches.append({
            "path": row["path"],
            "suite": body.get("suite"),
            "started": body.get("started"),
            "summary": body.get("summary"),
            "measures": body.get("measures"),
        })
    return sorted(matches, key = lambda r: r.get("started") or "", reverse = True)[:3]

def repo(input):
    path = _clean_path(input["path"])
    mount = _mount_info(path)
    if mount == None:
        _refuse(
            "repo",
            "no_mount",
            "no mounted repository record is at %s" % path,
            "name a mount path such as /repos/<name>; `board xray all` lists mounted repos",
            fields = {"path": path},
        )
    tree = _scan_tree(path)
    caps = _enabled_caps()
    wf = _effective_workflow(path, caps)
    rules = _effective_rules(path, tree["docs"], caps)
    context = _refs_summary(path)
    trew_runs = _latest_trew_runs(path)
    seen_runs = {r["path"]: True for r in context["runs"]}
    combined_runs = list(context["runs"])
    for tr in trew_runs:
        if tr["path"] not in seen_runs:
            combined_runs.append(tr)

    return {
        "path": path,
        "mount": mount,
        "tree": tree,
        "workflow": wf,
        "rules": rules,
        "open_tasks": context["open_tasks"],
        "decisions": context["decisions"],
        "runs": combined_runs[:5],
    }

def all(input):
    under = _clean_path(input.get("under") or "/repos")
    caps = _enabled_caps()
    all_mounts = _mounts_map()
    direct = []
    for p in sorted(all_mounts.keys()):
        # Direct mounts under `under` (skip nested mounts inside mounted boards).
        if under == "/":
            rest = p[1:]
        elif p.startswith(under + "/"):
            rest = p[len(under) + 1:]
        else:
            continue
        if not rest or "/" in rest:
            continue
        direct.append(p)

    fleet = _bulk_fleet_index(under, direct)
    commits = _mount_commits(under)
    repos = []
    for p in direct:
        prefix = p + "/"
        top_entries = board.entries(under = p, recursive = False)
        info = _mount_info(p, all_mounts, commits = commits)
        if info == None:
            continue
        bucket = fleet[p]
        stacks = dict(bucket["stacks"])
        has_agents = False
        for entry in top_entries:
            rel = entry["path"][len(prefix):] if entry["path"].startswith(prefix) else ""
            if not rel or "/" in rel:
                continue
            if rel in STACK_MANIFESTS:
                stacks[STACK_MANIFESTS[rel]] = True
            if rel == "AGENTS.md":
                has_agents = True
        wf = _effective_workflow(p, caps)
        repos.append({
            "path": p,
            "repo": info["repo"],
            "commit": info["commit"][:8] if info["commit"] else None,
            "stacks": sorted(stacks.keys()),
            "packages": len(bucket["packages"]),
            "ci_workflows": len(bucket["ci_workflows"]),
            "has_agents_md": has_agents,
            "skills": len(bucket["skills"]),
            "workflow": wf["workflow"] if wf != None else None,
            "workflow_layer": wf["source_layer"] if wf != None else None,
        })

    return {
        "under": under,
        "count": len(repos),
        "repos": repos,
    }

def _run_record(path, mount, report, suite, git_ref, started, finished):
    results = []
    for fact in report.get("facts", []):
        verdict = fact.get("verdict")
        if verdict == "not_applicable":
            continue
        entry = {"case": fact["id"]}
        if verdict == "pass":
            entry["outcome"] = "pass"
        elif verdict == "fail":
            entry["outcome"] = "fail"
            entry["note"] = fact.get("detail") or fact.get("observed") or "failed"
        elif verdict == "waived":
            entry["outcome"] = "skipped"
            entry["note"] = "waived: " + (fact.get("detail") or fact.get("observed") or "waived")
        else:
            entry["outcome"] = "error"
            entry["note"] = "unexpected verdict: " + str(verdict)
        results.append(entry)

    passed = report.get("passed", 0)
    failed = report.get("failed", 0)
    waived = report.get("waived", 0)
    na = report.get("not_applicable", 0)
    versions = {"repo": path}
    if mount.get("commit"):
        versions["commit"] = mount["commit"]
    if git_ref:
        versions["git_ref"] = git_ref

    return {
        "$type": "runs/run/v1",
        "suite": suite,
        "started": started,
        "finished": finished,
        "scope": "full",
        "dirty": git_ref == None,
        "versions": versions,
        "summary": "trew %s: %d passed, %d failed, %d waived (%d n/a)" % (
            report.get("repo", path), passed, failed, waived, na
        ),
        "measures": {
            "passed": passed,
            "failed": failed,
            "waived": waived,
            "not_applicable": na,
        },
        "results": results,
    }

def _resolve_standards(given):
    """Resolve the central trew standards.toml path from --standards or board-local /standards/trew.toml."""
    if given:
        return given
    loc, _ = board.locate("/standards/trew.toml")
    if loc != None and loc.get("exists") and loc.get("repository") and loc.get("path"):
        return loc["repository"].rstrip("/") + "/" + loc["path"].lstrip("/")
    _refuse(
        "compliance",
        "no_standards",
        "no --standards path given and /standards/trew.toml was not found on this board",
        "pass --standards /abs/path/standards.toml or add /standards/trew.toml to the board",
    )

def _run_trew(facts_only, git_ref, standards, repo_fs):
    """Run pull-based trew, preferring `trew-pull` when installed beside a legacy `trew` binary and falling back to `trew`."""
    if facts_only:
        pair = (programs.trew_pull_facts_ref, programs.trew_facts_ref) if git_ref else (programs.trew_pull_facts, programs.trew_facts)
    else:
        pair = (programs.trew_pull_check_ref, programs.trew_check_ref) if git_ref else (programs.trew_pull_check, programs.trew_check)

    if git_ref:
        out, err = board.run(pair[0], standards = standards, git_ref = git_ref, repo = repo_fs)
        if err != None:
            out, err = board.run(pair[1], standards = standards, git_ref = git_ref, repo = repo_fs)
    else:
        out, err = board.run(pair[0], standards = standards, repo = repo_fs)
        if err != None:
            out, err = board.run(pair[1], standards = standards, repo = repo_fs)
    return out, err

def compliance(input):
    path = _clean_path(input["path"])
    mount = _mount_info(path)
    if mount == None or not mount.get("repo"):
        _refuse(
            "compliance",
            "no_mount",
            "no mounted repository with a local path is at %s" % path,
            "name a mounted repo such as /repos/<name>",
            fields = {"path": path},
        )
    repo_fs = mount["repo"]
    if not repo_fs.startswith("/"):
        _refuse(
            "compliance",
            "relative_repo",
            "mount %s uses a non-absolute repo path %r; trew needs an absolute path" % (path, repo_fs),
            "set an absolute `repo` path on the mount record",
            fields = {"path": path, "repo": repo_fs},
        )

    standards = _resolve_standards(input.get("standards"))
    git_ref = input.get("git-ref")
    facts_only = input.get("facts", False)
    want_record = input.get("record", False)
    if want_record and "runs.record" not in _enabled_caps():
        _refuse(
            "compliance",
            "no_runs_record",
            "`runs.record` is not available on this board; enable the runs plugin on Board 0.9.0+",
            "upgrade to Board 0.9.0+ and run `board plugin enable runs`, or omit --record and pipe `run_record` to `board put`",
        )
    started = board.clock()["now"]

    out, err = _run_trew(facts_only, git_ref, standards, repo_fs)

    finished = board.clock()["now"]
    if err != None:
        _refuse(
            "compliance",
            "trew_failed",
            "could not run trew: %s" % err["message"],
            "install the pull-based `trew` CLI on PATH and verify --standards exists",
            fields = {"path": path, "standards": standards},
        )
    if out["exit"] not in (0, 1):
        _refuse(
            "compliance",
            "trew_error",
            "trew exited %d: %s" % (out["exit"], out["stderr"].strip()),
            "verify --standards is a valid trew standards.toml and trew supports `check --standards --json`",
            fields = {"exit": out["exit"]},
        )

    report = json.decode(out["stdout"], default = None)
    if report == None or type(report) != "dict":
        _refuse(
            "compliance",
            "bad_json",
            "trew did not output a JSON report",
            "check that the pull-based trew binary is on PATH",
        )

    name = path.rpartition("/")[2]
    suite = input.get("suite") or ("/suites/trew-" + name)
    run_record = _run_record(path, mount, report, suite, git_ref, started, finished)

    recorded = None
    if want_record:
        rec_out, rec_err = board.call("runs.record", {
            "suite": suite,
            "kind": "compliance",
            "method": "Pull-based trew compliance check via xray compliance.",
            "subjects": [path],
            "scope": "full",
            "dirty": git_ref == None,
            "started": started,
            "finished": finished,
            "versions": run_record["versions"],
            "summary": run_record["summary"],
            "measures": run_record["measures"],
            "results": run_record["results"],
            "written_by": "xray/compliance",
        })
        if rec_err != None:
            _refuse(
                "compliance",
                "record_failed",
                "could not record run via runs.record: %s" % rec_err["message"],
                rec_err.get("hint"),
                fields = rec_err,
            )
        recorded = rec_out

    return {
        "path": path,
        "repo": repo_fs,
        "git_ref": git_ref,
        "passed": report.get("passed", 0),
        "failed": report.get("failed", 0),
        "waived": report.get("waived", 0),
        "not_applicable": report.get("not_applicable", 0),
        "facts": report.get("facts", []),
        "run_record": run_record,
        "recorded": recorded,
    }
def fleet(input):
    args = input if input != None else {}
    under = _clean_path(args.get("under") or "/repos")
    standards = _resolve_standards(args.get("standards"))
    git_ref = args.get("git-ref")
    want_record = bool(args.get("record", False))
    include_empty = bool(args.get("include_empty", False))

    if want_record and "runs.record" not in _enabled_caps():
        _refuse(
            "fleet",
            "no_runs_record",
            "`runs.record` is not available on this board; enable the runs plugin on Board 0.9.0+",
            "upgrade to Board 0.9.0+ and run `board plugin enable runs`, or omit --record",
        )

    mounts = _mounts_map()
    prefix = "" if under == "/" else under + "/"
    mount_paths = sorted([
        p for p in mounts
        if p.startswith(prefix) and "/" not in p[len(prefix):]
    ])

    repos = []
    errors = []
    green = 0
    failing = 0
    skipped_no_facts = 0
    skipped_no_path = 0
    recorded_count = 0

    for path in mount_paths:
        mount = _mount_info(path, mounts = mounts)
        if mount == None or not mount.get("repo") or not mount["repo"].startswith("/"):
            skipped_no_path += 1
            continue
        repo_fs = mount["repo"]
        started = board.clock()["now"]
        out, err = _run_trew(False, git_ref, standards, repo_fs)
        finished = board.clock()["now"]

        if err != None:
            errors.append({"path": path, "error": err.get("message") or "trew failed"})
            continue
        if out["exit"] not in (0, 1):
            errors.append({"path": path, "error": (out.get("stderr") or "").strip() or ("exit " + str(out["exit"]))})
            continue

        report = json.decode(out["stdout"], default = None)
        if report == None or type(report) != "dict":
            errors.append({"path": path, "error": "invalid JSON output from trew"})
            continue

        passed = report.get("passed", 0)
        failed = report.get("failed", 0)
        waived = report.get("waived", 0)
        not_applicable = report.get("not_applicable", 0)
        applicable = passed + failed + waived

        if applicable == 0:
            skipped_no_facts += 1
            if not include_empty:
                continue

        if applicable > 0:
            if failed == 0:
                green += 1
            else:
                failing += 1

        name = path.rpartition("/")[2]
        suite = "/suites/trew-" + name
        recorded_path = None
        if want_record and applicable > 0:
            run_record = _run_record(path, mount, report, suite, git_ref, started, finished)
            rec_out, rec_err = board.call("runs.record", {
                "suite": suite,
                "kind": "compliance",
                "method": "Pull-based trew compliance check via xray fleet.",
                "subjects": [path],
                "scope": "full",
                "dirty": git_ref == None,
                "started": started,
                "finished": finished,
                "versions": run_record["versions"],
                "summary": run_record["summary"],
                "measures": run_record["measures"],
                "results": run_record["results"],
                "written_by": "xray/compliance",
            })
            if rec_err != None:
                errors.append({"path": path, "error": "runs.record failed: " + (rec_err.get("message") or "")})
            else:
                recorded_path = rec_out.get("path") if type(rec_out) == "dict" else None
                recorded_count += 1

        failing_facts = sorted([
            f["id"] for f in (report.get("facts") or [])
            if f.get("verdict") == "fail" and f.get("id")
        ])
        entry = {
            "path": path,
            "name": name,
            "passed": passed,
            "failed": failed,
            "waived": waived,
            "not_applicable": not_applicable,
            "failing_facts": failing_facts,
        }
        if recorded_path:
            entry["recorded"] = recorded_path
        repos.append(entry)

    repos = sorted(repos, key = lambda r: (-r["failed"], r["name"]))
    return {
        "under": under,
        "standards": standards,
        "git_ref": git_ref,
        "total_mounts": len(mount_paths),
        "scanned": green + failing,
        "green": green,
        "failing": failing,
        "skipped_no_facts": skipped_no_facts,
        "skipped_no_path": skipped_no_path,
        "errors_count": len(errors),
        "recorded_count": recorded_count,
        "repos": repos,
        "errors": errors,
    }
