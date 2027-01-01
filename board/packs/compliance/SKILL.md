---
name: compliance
description: Pure-Starlark mounted plugin pack summarizing recorded trew compliance runs across repositories.
---

# compliance

Reads recorded `runs/run/v1` compliance runs from the board index (written by `board xray compliance --record` or `board runs record`). Runs with zero external programs so it can be shared from a mounted repository via `.board/board.json`'s `plugin_paths`.

## Commands

- `board compliance status [--failing] [--prefix /suites/trew-]` — Fleet scorecard across the latest recorded run per suite, with failing-count deltas vs the previous run.
- `board compliance failures [--prefix /suites/trew-]` — Rank every failing fact across the fleet by number of affected repositories.
- `board compliance history --repo <name> [--limit 10]` — Per-repository compliance run history with fixed and regressed facts between runs.
