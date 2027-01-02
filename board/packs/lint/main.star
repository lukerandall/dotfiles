# The lint plugin (README.md): lint.run calls each lint a lint/lint/v1
# record under /lints/ names and lists its findings; lint.handoffs and
# lint.root-files are lints. Nothing here writes, and no finding refuses
# anything: lint.run calls only a capability that `board.capabilities()`
# lists as read-only, which no capability that runs a program is.

LINT_TYPE = "lint/lint/v1"

UNKNOWN_SIZE = "was not checked, because Board does not know its size: its link is broken, or Board cannot read the file or has not fetched it"

NO_LINTS = "No lint is on: write a lint/lint/v1 record under /lints/ that names a lint's capability, such as lint.handoffs."

def run(input):
    wanted = input.get("lint")
    records = board.records(under = "/lints")
    if wanted != None:
        if wanted.endswith(".json"):
            wanted = wanted[:-len(".json")]
        records = [record for record in records if record["path"] == wanted]
        if not records:
            refuse(
                "lint::run::unknown_lint",
                "no lint record is at %s" % wanted,
                "name a lint/lint/v1 record under /lints/, or leave out --lint to run them all",
            )
    read_only = _read_only() if records else {}
    entries = [_entry(record, read_only) for record in records]
    failed = [entry for entry in entries if "failure" in entry]
    found = [entry for entry in entries if "failure" not in entry and entry["findings"]]
    clean = [entry for entry in entries if "failure" not in entry and not entry["findings"]]
    total = 0
    for entry in entries:
        total += len(entry["findings"])
    output = {"lints": failed + found + clean, "total": total, "failed": len(failed)}
    if not entries:
        output["note"] = NO_LINTS
    return output

def _read_only():
    """Each capability of an enabled plugin as `<plugin>.<capability>`,
    mapped to whether its manifest declares it read-only."""
    return {name: info["read_only"] for name, info in board.capabilities().items()}

def _entry(record, read_only):
    """One lint's entry: its findings, or why it could not run."""
    path = record["path"]
    body = record["body"]
    why = _unreadable(record)
    if why != None:
        return {"lint": path, "findings": [], "failure": {"code": "lint::lint::invalid", "message": why}}
    entry = {"lint": path, "call": body["call"], "says": body["says"], "findings": []}
    why = _uncallable(body["call"], read_only)
    if why != None:
        entry["failure"] = {"code": "lint::lint::invalid", "message": "%s: %s" % (path, why)}
        return entry
    output, error = board.call(body["call"], body.get("input", {}))
    if error != None:
        entry["failure"] = {"code": error["code"], "message": error["message"]}
        return entry
    findings = output.get("findings") if type(output) == "dict" else None
    if not _well_formed(findings):
        entry["failure"] = {
            "code": "lint::run::bad_findings",
            "message": "%s returned no findings list of {path, says}, so it is not a lint" % body["call"],
        }
        return entry
    entry["findings"] = [{"path": finding["path"], "says": finding["says"]} for finding in findings]
    return entry

def _unreadable(record):
    """Why `record` is no lint Board can run, or None."""
    if record["degraded"] != None:
        return "Board reads %s as degraded (%s); fix the record" % (record["path"], record["degraded"])
    if record["type"] != LINT_TYPE:
        return "%s is a %s, not a %s" % (record["path"], record["type"], LINT_TYPE)
    if type(record["body"]) != "dict":
        return "Board cannot read %s's body" % record["path"]
    return None

def _uncallable(target, read_only):
    """Why lint.run does not call `target`, or None: a lint must write
    nothing, so a capability Board does not list as read-only, such as one
    that runs a program, is not called, and lint.run is not called from
    itself."""
    if target == "lint.run":
        return "it names lint.run itself, which would run every lint again; name a lint's capability"
    if target not in read_only:
        return "Board lists no capability %s of an enabled plugin, so lint.run cannot tell that it writes nothing" % target
    if not read_only[target]:
        return "Board does not list %s as read-only, because it may write or runs a program, so lint.run does not call it" % target
    return None

def _well_formed(findings):
    """Whether `findings` is a list of {path, says} with text in each."""
    if type(findings) != "list":
        return False
    for finding in findings:
        if type(finding) != "dict":
            return False
        if type(finding.get("path")) != "string" or type(finding.get("says")) != "string":
            return False
    return True

def handoffs(input):
    glob = input.get("glob", "/projects/*/handoff.md")
    max_bytes = input.get("max_bytes", 8000)
    dated = input.get("dated_headings", 3)
    rows = board.entries(glob = glob, text = True)
    findings = []
    for row in rows:
        path, size, text = row["path"], row["size"], row["text"]
        if size == None:
            findings.append({"path": path, "says": UNKNOWN_SIZE})
            continue
        if size > max_bytes:
            findings.append({
                "path": path,
                "says": "holds %s bytes, over its budget of %s" % (_thousands(size), _thousands(max_bytes)),
            })
        headings = _dated_headings(text or "")
        if headings >= dated:
            findings.append({
                "path": path,
                "says": "has %d headings that carry a date, at least %d, so it reads as dated history" % (headings, dated),
            })
    return {"findings": findings}

def _dated_headings(text):
    """The Markdown headings in `text`, outside code fences, that carry a
    date written as YYYY-MM-DD."""
    count = 0
    fenced = False
    for line in text.splitlines():
        stripped = line.lstrip(" ")
        if stripped.startswith("```") or stripped.startswith("~~~"):
            fenced = not fenced
        elif not fenced and _heading(stripped) and _has_date(stripped):
            count += 1
    return count

def _heading(line):
    """Whether `line` is an ATX heading: one to six `#` and then a space."""
    marks = len(line) - len(line.lstrip("#"))
    return marks >= 1 and marks <= 6 and line[marks:marks + 1] in (" ", "\t")

def _has_date(line):
    """Whether `line` holds a date written as YYYY-MM-DD."""
    for at in range(len(line) - 9):
        part = line[at:at + 10]
        if part[4] == "-" and part[7] == "-" and (part[0:4] + part[5:7] + part[8:10]).isdigit():
            return True
    return False

def _thousands(number):
    """`number` with a comma between each group of three digits."""
    digits = str(number)
    groups = []
    for _ in range(len(digits)):
        if len(digits) <= 3:
            break
        groups.insert(0, digits[-3:])
        digits = digits[:-3]
    groups.insert(0, digits)
    return ",".join(groups)

def root_files(input):
    """Each file directly at the board root whose file name `allow` does
    not name. The index lists a record by its logical path, without its
    extension, so the name compared is its file name."""
    allowed = {name: True for name in input["allow"]}
    rows = board.entries(under = "/", recursive = False)
    findings = []
    for row in rows:
        logical, name = row["path"], row["file"]
        if name not in allowed:
            findings.append({
                "path": logical,
                "says": "%s is at the board root, and the allow list does not name it" % name,
            })
    return {"findings": findings}
