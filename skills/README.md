# Agent skills

Claude Code and Codex read skills from `~/.agents/skills`, one folder per
skill. Claude Code reaches them through the symlink
`~/.claude/skills -> ~/.agents/skills`. The folders in `~/.agents/skills` come
from several places, and each kind is updated in its own way.

## Skills kept in these dotfiles

Each folder in this directory is a skill. `links.tsv` lists each one, and
`./link-dotfiles.sh` links `skills/<name>` to `~/.agents/skills/<name>`. It
refuses, and changes nothing, when another file or folder already has that
name. Add a line to `links.tsv` for each new skill.

Run it from the primary checkout at `~/Code/dotfiles`, never from a worktree,
because each link points into the checkout that ran it.

These skills started as copies of skills from github.com/mattpocock/skills.
Several have been changed to write board records (tasks, decisions, questions
and rules) in place of GitHub issues or files in the repository. Edit them
here, never in `~/.agents/skills`, and never reinstall them with
`npx skills`, which would replace the edits.

## Board's skills

Board ships a skill for each of its plugins, such as `tasks`, `plans`,
`workflow` and `rules`. `board skills install` writes them into
`~/.claude/skills`, which is the same folder as `~/.agents/skills`. Each of
these folders holds a `.board-skill` file that names the Board version that
wrote it. Run `board skills install` again after each upgrade of Board, and
`board skills list` to see which are installed.

## Skills from the Board repository

Some skills live in the Board repository's `skills/` folder, such as `work`,
`handoff` and the `audit` skills. Each one is a symlink from
`~/.agents/skills/<name>` to `~/Code/board/skills/<name>`, so it changes when
that checkout changes.

## Other skills

A few tools install their own skill, such as `deadband`, `mxv` and
`starmap`; the skill's frontmatter names the tool and its version under
`metadata`. The AWS skills hold a `.aws-skill-metadata` file. Update these
skills through the tool that installed them.
