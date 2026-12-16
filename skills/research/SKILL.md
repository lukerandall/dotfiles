---
name: research
description: Investigate a question against high-trust primary sources and capture the findings as a Markdown file in the repo. Use when the user wants a topic researched, docs or API facts gathered, or reading legwork delegated to a background agent.
---

Spin up a **background agent** to do the research, so you keep working while it reads.

Its job:

1. Investigate the question against **primary sources** (official docs, source code, specs, first-party APIs), not a secondary write-up of them. Follow every claim back to the source that owns it.
2. Write the findings to a single Markdown file, citing each claim's source.
3. Save it where the repo already keeps such notes; match the existing convention, and if there is none, put it somewhere sensible and say where.

When the research serves a Board change (`/changes/<name>` in the board the `work` skill names for the repository), the findings must reach the change's builders:

4. Write the findings into that board with `board -C <board> put /changes/<name>/research-<slug>.md --file < findings.md`.
5. Link the path from the change with `board -C <board> workflow next --change /changes/<name> --stay --link research=<path>`, so every later brief lists it. Keep the findings short.

When no change exists but the findings concern a project in the board, write them with `board -C <board> put /projects/<project>/research/<slug>-<yyyymmdd>.md --file < findings.md`.
