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

def _mount_info(path, mounts = None):
    """Resolve mount metadata for `path` using pointer index + board.locate."""
    if mounts == None:
        mounts = _mounts_map()
    if path not in mounts:
        return None
    loc, _ = board.locate(path + "/_", missing = True)
    if loc == None or loc.get("mounts", 0) == 0:
        return None
    commit = None
    for row in board.records(under = path):
        if row["repo"] and row["repo"] != "worktree":
            commit = row["repo"]
            break
    return {
        "path": path,
        "repo": loc["repository"],
        "commit": commit,
    }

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
    mounts = []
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
        info = _mount_info(p, all_mounts)
        if info != None:
            mounts.append(info)

    repos = []
    for info in sorted(mounts, key = lambda m: m["path"]):
        p = info["path"]
        tree = _scan_tree(p)
        wf = _effective_workflow(p, caps)
        repos.append({
            "path": p,
            "repo": info["repo"],
            "commit": info["commit"][:8] if info["commit"] else None,
            "files": tree["files"],
            "stacks": tree["stacks"],
            "packages": len(tree["packages"]),
            "ci_workflows": len(tree["ci_workflows"]),
            "has_agents_md": (p + "/AGENTS.md") in tree["docs"],
            "skills": len(tree["skills"]),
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

    standards = input["standards"]
    git_ref = input.get("git-ref")
    facts_only = input.get("facts", False)
    started = board.clock()["now"]

    if facts_only:
        if git_ref:
            out, err = board.run(programs.trew_facts_ref, standards = standards, git_ref = git_ref, repo = repo_fs)
        else:
            out, err = board.run(programs.trew_facts, standards = standards, repo = repo_fs)
    elif git_ref:
        out, err = board.run(programs.trew_check_ref, standards = standards, git_ref = git_ref, repo = repo_fs)
    else:
        out, err = board.run(programs.trew_check, standards = standards, repo = repo_fs)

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
    }
