# My dotfiles

Bash 3.2-compatible setup for this macOS machine. Configuration stays in its
existing directories; `links.tsv` explicitly lists every installed link.
Setup never discovers dotfiles from arbitrary top-level filenames.

## Setup

Run from any directory:

```bash
/path/to/dotfiles/setup.sh --dry-run all
/path/to/dotfiles/setup.sh all
```

No arguments prints help. Run individual stages, or a sequence, with:

```bash
./setup.sh packages links runtimes plugins
./setup.sh shell
```

| Stage | Responsibility |
| --- | --- |
| `homebrew` | Install Homebrew only when missing. |
| `packages` | Install the Brewfile with `--no-upgrade`; no cleanup or removals. |
| `links` | Validate every destination, create missing parent directories, and install explicit links. |
| `runtimes` | Install the linked global mise tool declarations, from outside this checkout. |
| `plugins` | Reconcile Fisher plugins when declarations or installed files differ, then restore Neovim's tracked lockfile. |
| `shell` | Register and select `/opt/homebrew/bin/fish`, preserving the stable symlink path. |
| `macos` | Apply the existing Finder, Dock, dialog, trackpad, keyboard, and Quick Look preferences. |

Stages stop on errors. Dry-run only describes stages and validates planned
links; it does not simulate network availability, credentials, or installations.
Homebrew and App Store installation may require interaction. The shell stage may
ask for your password. macOS permission grants and account sign-ins remain manual.
The Brewfile declares formula-level trust for the Atlassian CLI and the
crumbverse apps with `trusted: true`. Homebrew Bundle applies these declarations
before loading the formulae; neither entire tap is trusted by setup.

The links stage makes no changes if it finds a conflict. Existing correct links
are skipped, including equivalent relative symlinks. Files, directories, and
incorrect or dangling links are preserved; back them up or resolve them explicitly
before rerunning. The manifest currently targets `$HOME/.config`; alternate XDG
configuration locations are not supported.

Standalone commands remain available:

```bash
./link-dotfiles.sh --dry-run
./setup-shell.sh
./settings.sh
./doctor.sh
```

## Plugins and local state

`fish/fish_plugins` declares plugins. Fisher's bootstrap source is pinned to its
4.4.5 revision. Downloaded Fisher/fzf implementations and fish universal
variables are ignored rather than versioned. Authored functions and the other
existing completions remain tracked. Existing downloaded files are retained
locally during this migration. If Fisher reports conflicts with old unmanaged
plugin files, move those named files aside explicitly and rerun the plugins stage.

Fisher's declaration is preserved even if installation fails; setup verifies
plugin membership and recorded installed files before continuing. Already
reconciled fish plugins are not updated. The bootstrap environment suppresses
this repo's fish startup integrations while allowing Fisher's universal state.
Neovim restores the revisions in `nvim/lazy-lock.json` on each plugins-stage run.

Runtime entries using `latest` and unpinned fish plugin declarations still float
when an installation or reconciliation is required. This is not a fully pinned
machine image. Ordinary package setup does not upgrade existing packages; tool
and plugin updates remain explicit maintenance actions outside this installer.
Review changes to the Neovim lockfile after intentional editor updates.

`fish/local.fish`, credentials, histories, local mise keys, and per-repository jj
configuration remain local. This migration does not import more machine settings.

## Checks

Install `shellcheck`, `shfmt`, `fish`, `starship`, and `jj`, plus macOS’s system `zsh` (the Brewfile includes them), then:

```bash
./check.sh
```

Checks include ShellCheck, shfmt, authored fish syntax/formatting, zsh syntax/startup, and Bash
regression tests in isolated temporary homes. External account and installer
commands are mocked; tests do not install apps or change your login shell.
GitHub Actions runs the same command on macOS.

Format Bash with `shfmt -w -i 4 -ci ./*.sh scripts/*.sh tests/*.sh`; format authored
fish files with `fish_indent -w`. Runtime-generated files are excluded from checks.
Ruby and Python are no longer required for repository setup or its tests; Ruby
remains in the global mise configuration for development.

## Machine doctor and recovery

`./doctor.sh` checks selected executables on PATH, every managed link, installed
global mise tools, Fisher/fzf function files, and the stable macOS login shell.
It makes no repairs or authentication/network probes and exits nonzero when it
finds an issue. This is a basic setup check, not a full Brewfile, plugin integrity,
account, preference, or service-health audit.

Review reported links with `./link-dotfiles.sh --dry-run`; preserve conflicting
local files before running the links stage. Use `./setup.sh runtimes` for missing
mise tools, `./setup.sh plugins` to reconcile plugins, and `./setup.sh shell` for
the login shell. Package installation is the separate `packages` stage.

## Workspace tools and remaining setup

Shade is installed by mise from the pinned public source revision in
`mise/config.toml`. Its config retains only workspace and code directories;
container provisioning, mounts, secret injection, and Zellij integration are
removed. Zellij is no longer managed. Shade updates require explicitly changing
the revision and reinstalling through the runtimes stage.

Raycast settings use its online sync. Fonts are deferred. SSH and GitHub CLI portable settings are managed as described below; host
entries, keys, authentication, and account metadata stay local. macOS setup captures the existing preferences,
including Dock auto-hide and icon size 36, without restarting applications.
Finder shows external drives and removable media on the desktop, while hiding
internal drives. Built-in and Bluetooth trackpads use tap-to-click and two-finger
secondary click. Held keys repeat
instead of opening the accent picker. Caps Lock maps to Control using native
modifier preferences for keyboards connected during setup; other remaps are
preserved. Log out and back in after applying these settings, and rerun the macOS
stage after connecting a new keyboard. Keyboard IDs are discovered at runtime
and are not stored in this repo. Repeat speed and delay retain their existing values.

## Fallback zsh

`zshrc` supplies a basic prompt, history, vi keys, and built-in completion. It
preserves the inherited PATH and adds Homebrew, mise shims, Cargo, Postgres.app and
local executables, then loads `~/.zshrc.local` when it exists. Neovim is used if
available, otherwise vi. It loads no plugins and downloads nothing. Fish remains
the primary shell.

The old `zsh/` helpers are removed and `~/.zsh` is no longer managed. An existing
`~/.zsh` link may remain dangling; zsh no longer reads it. Existing history and
plugin installations outside the repo have not been deleted.

## Fish startup

Shared environment, optional `fish/local.fish`, mise runtime paths, and OrbStack
load in both shell modes. Prompts, bindings, abbreviations, aliases, 1Password
shell plugins, and interactive integrations run only in interactive shells.
Local overrides and third-party scripts still control their own behavior.

The authored `fish/conf.d/mise-activate.fish` shadows Homebrew’s vendor hook;
`config.fish` owns the single activation. Rustup, jj, fx, and acli completions
autoload on first use. The optional argc checkout is relative to `$HOME`.
Starship custom modules use `/bin/sh` to avoid recursively loading fish, and
external prompt commands retain the effective 500 ms timeout.

## Shared agent instructions

`agents/instructions.md` is the single source for `~/.claude/CLAUDE.md` and
`~/.codex/AGENTS.md`. Only general preferences belong here; company-specific and
personal information other than the owner’s name must stay out of the repo.
Codex configuration, authentication, project trust, and application state remain
local. The original Codex instructions were backed up locally during migration.

## SSH and GitHub CLI

Only `~/.ssh/config` and `~/.config/gh/config.yml` are linked, not their parent
directories. SSH loads optional `~/.ssh/config.local` first, then supplies
60-second connection keepalives with three unanswered probes allowed. Local
host settings take precedence. Keep hosts, usernames, identities, generated
includes, and other private settings in the local file. Keep its permissions at
600 and the `.ssh` directory at 700. Existing keys and known-hosts remain local.

Before first linking on an existing machine, move its SSH config to
`~/.ssh/config.local` (merge deliberately if that file already exists), and back
up the GitHub CLI config outside the repo. The links stage refuses to overwrite
either file. This machine's existing SSH config was preserved in `config.local`,
and its GitHub CLI config in `~/.config/gh/config.yml.before-dotfiles`.

GitHub CLI uses HTTPS, enabled prompts, and `gh co` for `gh pr checkout`.
Authentication, `hosts.yml`, and keychain state stay local; editor and pager use
the usual environment/default behavior. Since the config is linked, changes
made with `gh config` or `gh alias` may edit the tracked file: review them before
committing and never put credentials or private account settings there.
