# `xray` — Board user-global plugin

Repo xray and pull-based `trew` compliance views across mounted repositories,
installed to `~/.config/board/plugins/xray` via `links.tsv`.

Requires Board with first-class user-global Starlark plugins (`~/.config/board/plugins`).

## Capabilities

- `board xray repo --path /repos/<name>` — structural & board-context summary
  for one mounted repository: detected stacks/manifests, packages/crates, CI
  workflows, docs/skills, effective workflow (`workflow.resolve`, including
  personal overlays), active rules (`rules.for-path`, including personal
  overrides/waivers), open tasks, recent decisions, and latest runs.
- `board xray all` — compact fleet overview of every mounted repository under
  `/repos` (or `--under <prefix>`).
- `board xray compliance --path /repos/<name> [--standards /abs/path/standards.toml] [--git-ref origin/main] [--suite /suites/trew-<name>] [--facts] [--record]`
  — runs pull-based `trew` (preferring `trew-pull` when installed beside a
  legacy `trew`, falling back to `trew`) against the mounted repository using
  `--standards` or board-local `/standards/trew.toml`, and returns structured
  pass/fail/waived results plus a schema-valid `runs/run/v1` `run_record` ready
  to pipe into `board put` (or pass `--record` on Board 0.9.0+ to persist it
  directly via `runs.record`).

## Enabling in a board

```sh
board plugin enable xray
```
