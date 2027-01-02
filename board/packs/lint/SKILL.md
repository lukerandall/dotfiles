---
name: lint
description: 'Reports what in a board needs tidying, such as an oversized handoff or a stray file at the board root, and refuses nothing. Use it when you tidy a board or turn on a lint a plugin ships.'
---

# lint

The lint plugin reports what in a board needs tidying. It writes nothing
and refuses nothing: you, or the person you work for, decide what to fix.

## Tidy a board

1. Run `board -C <board> check`. It reports every dangling, unreadable and
   wrong-typed reference. The lint plugin does not repeat those.
2. Run `board -C <board> call lint.run`. It calls each lint the board turns
   on and lists each one with its findings, or with why it could not run.
   Lints that could not run come first, then lints with findings, then clean
   ones. `total` counts the findings, and `failed` the lints that could not
   run.
3. Fix what the person asks you to fix. A finding names the entry in `path`
   and what is wrong in `says`.

`board -C <board> call lint.run --lint /lints/<name>` runs one lint alone.
A `--lint` path that names no lint record is refused with
`lint::run::unknown_lint`.

When the board turns on no lint, `lints` is empty and `note` says how to
turn one on.

## Turn a lint on

A lint is a capability that takes an object and returns
`{"findings": [{"path": "...", "says": "..."}]}`. A board turns it on with a
`lint/lint/v1` record under `/lints/`:

    echo '{"$type": "lint/lint/v1", "call": "lint.handoffs", "input": {"max_bytes": 8000}, "says": "A handoff over 8,000 bytes or written as dated history is hard to pick up."}' \
      | board -C <board> put /lints/handoffs

- `call` names the capability as `<plugin>.<capability>`. It must be a
  capability of an enabled plugin declared read-only, which one that runs a
  program is not, and not `lint.run`; `lint.run` reports any other as
  `lint::lint::invalid` and does not call it.
- `input` is the object it is called with; leave it out for `{}`.
- `says` is what the lint looks for and why. `lint.run` shows it beside the
  findings.

A plugin that ships a lint says in its own skill which record to write.

## Why a lint could not run

| Code | Means | Fix |
| --- | --- | --- |
| `lint::lint::invalid` | Board cannot read the record under `/lints/` as a `lint/lint/v1`, or its `call` may write or is `lint.run` | Fix the record, or name a read-only lint |
| `lint::run::bad_findings` | The capability returned no `findings` list of `{path, says}` | Name a lint's capability, or fix the lint |
| `board::plugin::not_enabled` | The board does not enable the plugin `call` names | Enable that plugin, or remove the record |
| any other code | The capability refused, as its message says | Fix the record's `input`, or the lint |

## lint.handoffs

`lint.handoffs` finds a handoff that holds more than `max_bytes` bytes
(8,000 by default), and one with at least `dated_headings` headings that
carry a date written as `YYYY-MM-DD` (3 by default), which is how a handoff
written as dated history reads. `glob` chooses the handoffs, an SQLite GLOB
of logical paths, `/projects/*/handoff.md` by default. A handoff whose size
Board does not know, such as a broken link, gets a finding that says it was
not checked.

## lint.root-files

`lint.root-files` finds each file directly at the board root whose file
name `allow` does not name, such as a scratch file left there. `allow` is
required; an empty list finds every root file. Name a record by its file
name, such as `queue.json`. Folders are not looked at. Turn it on with:

    echo '{"$type": "lint/lint/v1", "call": "lint.root-files", "input": {"allow": ["AGENTS.md", ".gitignore"]}, "says": "A file at the board root that no one listed is probably left over."}' \
      | board -C <board> put /lints/root-files
