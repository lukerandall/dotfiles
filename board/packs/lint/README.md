# lint

A plugin shipped with Board as a Starlark folder that lints a board and
reports what needs tidying. It writes nothing, and no finding refuses
anything. `board check` stays the structural check: it reports every
dangling, unreadable and wrong-typed reference, and this plugin does not
repeat it.

## Lints

A lint is any capability that takes an object and returns
`{"findings": [{"path", "says"}]}`. A board turns one on with a
`lint/lint/v1` record at `/lints/<name>`:

```json
{
  "$type": "lint/lint/v1",
  "call": "lint.handoffs",
  "input": {"max_bytes": 8000, "dated_headings": 3},
  "says": "A handoff over 8,000 bytes or written as dated history is hard to pick up."
}
```

| Field | Means | Shape |
| --- | --- | --- |
| `call` | the capability that runs the lint | `CapabilityTarget`, `<plugin>.<capability>` |
| `input` | the object it is called with | an object, `{}` when left out |
| `says` | what the lint looks for and why, shown beside its findings | `Prose` |

A plugin contributes a lint by shipping such a capability and saying in its
skill which record to write. A lint must write nothing: lint.run calls a
capability only when `board.capabilities()` lists it as read-only, and never
calls lint.run itself. Lints run through `board.records`, `board.entries`,
`board.capabilities` and `board.call`, with no external programs.

## Capabilities

`lint.run [--lint <path>]` reads every record under `/lints/`, or only the
one `--lint` names, calls each lint and returns one entry per record:

```json
{
  "lints": [
    {"lint": "/lints/broken", "findings": [], "failure": {"code": "lint::lint::invalid", "message": "..."}},
    {"lint": "/lints/handoffs", "call": "lint.handoffs", "says": "...", "findings": [{"path": "/projects/a/handoff.md", "says": "holds 9,138 bytes, over its budget of 8,000"}]}
  ],
  "total": 1,
  "failed": 1
}
```

Failed lints come first, then lints with findings, then clean ones, each in
path order. With no record under `/lints/`, `lints` is empty and `note` says
how to add one. It answers whenever it ran; its manifest `timeout` raises
the call's ceiling to 120 seconds, which every lint it calls shares.

`lint.handoffs` takes `glob` (an SQLite GLOB of logical paths, default
`/projects/*/handoff.md`), `max_bytes` (default 8,000) and `dated_headings`
(default 3). It finds a handoff over `max_bytes` bytes, and one with at
least `dated_headings` Markdown headings, outside code fences, that carry a
date written as `YYYY-MM-DD`. It reads the index through `board.entries`,
because a Markdown file is not a record, so `board.records` cannot see its
size or text, while the index's `entries.size` and `texts.body` can.
`texts.body` holds the first 64 KiB of a file, so a dated heading past that
is not counted. `entries.size` is null for a broken link, a file Board
cannot read and a file a mounted partial clone has not fetched; such a
handoff gets one finding that says it was not checked, and the others are
still checked.

`lint.root-files` takes `allow`, a list of file names, and finds each file
directly at the board root whose file name the list does not name. It
compares the file's name in the folder, so a record is allowed as
`queue.json` and found at its logical path, `/queue`. Folders and the files
in them are not looked at. It reads the index's `entries` through
`board.entries`, because `board.records` lists only records.

## Failures

| Step | What fails | Result |
| --- | --- | --- |
| read | a record under `/lints/` is not a whole `lint/lint/v1` | its entry's failure is `lint::lint::invalid`; the other lints run |
| read | a record's `call` is lint.run, a capability of no enabled plugin, or one `board.capabilities()` does not list as read-only | its entry's failure is `lint::lint::invalid`, and the capability is not called |
| call | the capability is not enabled, or refuses | its entry carries the refusal's code and message; the run goes on |
| call | a lint returns no `findings` list of `{path, says}` | its entry's failure is `lint::run::bad_findings` |
| input | lint.root-files gets no `allow`, or one that is not a list of names | Board refuses the call with `board::plugin::bad_input` before the lint runs |
| check | the index does not know a handoff's size | lint.handoffs gives a finding that says the handoff was not checked, and checks the others |
| run | `--lint` names no lint record | `lint::run::unknown_lint`, before any lint runs |
| run | the call passes its ceiling | `run_deadline`, with no output; run one lint with `--lint` |
