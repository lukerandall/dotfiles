# Minimal fallback shell. Fish owns the full interactive setup.
typeset -U path
path=(
    "$HOME/.local/bin"
    "$HOME/.local/share/mise/shims"
    "$HOME/.cargo/bin"
    /Applications/Postgres.app/Contents/Versions/latest/bin
    /opt/homebrew/bin
    /usr/local/bin
    $path
)
export PATH

[[ -o interactive ]] || return

HISTFILE="$HOME/.zsh_history"
HISTSIZE=5000
SAVEHIST=10000
setopt append_history inc_append_history hist_ignore_dups

# Built-in completion only; skip insecure directories and avoid a dump cache.
autoload -Uz compinit
compinit -i -D
bindkey -v
bindkey '^R' history-incremental-search-backward

if [[ -z ${EDITOR:-} ]]; then
    if (( $+commands[nvim] )); then
        export EDITOR=nvim
    else
        export EDITOR=vi
    fi
fi
export PAGER=${PAGER:-less}
PROMPT='%n@%m %~ %# '

if [[ -f "$HOME/.zshrc.local" ]]; then
    source "$HOME/.zshrc.local"
fi
