# Setup needs fish universal variables but must not activate interactive tooling.
if set -q DOTFILES_BOOTSTRAP
    return
end

set -x EDITOR nvim
set -x GOPATH $HOME/Code/go
set -x TZ_LIST "Europe/Berlin,Berlin;Africa/Johannesburg,South Africa;US/Arizona,Arizona;US/Pacific"

fish_add_path --global /opt/homebrew/bin
fish_add_path --global /Applications/Postgres.app/Contents/Versions/latest/bin
fish_add_path --global /Applications/Docker.app/Contents/Resources/bin/
fish_add_path --global "$HOME/.local/bin"
fish_add_path --global "$HOME/.cargo/bin"
fish_add_path --global "$GOPATH/bin"

set LOCAL_CONFIG $HOME/.config/fish/local.fish
if test -e $LOCAL_CONFIG
    source $LOCAL_CONFIG
end

# Runtime paths and OrbStack's environment are useful to scripts too.
if command -q mise
    if status is-interactive
        mise activate fish | source
    else
        mise activate fish --shims | source
    end
end

if test -f "$HOME/.orbstack/shell/init2.fish"
    source "$HOME/.orbstack/shell/init2.fish"
end

# Prompts, bindings, abbreviations, and completions belong only in terminals.
if not status is-interactive
    return
end

set -g fish_greeting
set -g fish_key_bindings fish_hybrid_key_bindings
set -g FZF_DEFAULT_OPTS "\
--color=bg+:#363a4f,bg:#24273a,spinner:#f4dbd6,hl:#ed8796 \
--color=fg:#cad3f5,header:#ed8796,info:#c6a0f6,pointer:#f4dbd6 \
--color=marker:#f4dbd6,fg+:#cad3f5,prompt:#c6a0f6,hl+:#ed8796"

if functions -q fzf_configure_bindings
    fzf_configure_bindings --directory=\ct --git_status=\cs --git_log=\cg --history=\ch --variables=\cv
end

if command -v atuin >/dev/null
    atuin init fish | source
end

if command -v starship >/dev/null
    starship init fish | source
end

if command -v zoxide >/dev/null
    zoxide init fish | source
end

if command -v shade >/dev/null
    shade init fish | source
end

if test -f $HOME/.op/plugins.sh
    source $HOME/.op/plugins.sh
end

abbr --add be bundle exec
abbr --add dc docker compose
abbr --add tf terraform
abbr --add nv nvim
abbr --add v nvim
abbr --add mr mise run
abbr --add serve python3 -m http.server -b localhost
abbr --add ls eza
abbr --add vim nvim
abbr --add ungron gron --ungron

alias gist "gh gist create"
alias cat bat
alias less bat

# argc-completions
if command -q argc; and test -d "$HOME/Code/argc-completions"
    set -gx ARGC_COMPLETIONS_ROOT "$HOME/Code/argc-completions"
    set -gx ARGC_COMPLETIONS_PATH "$ARGC_COMPLETIONS_ROOT/completions/macos:$ARGC_COMPLETIONS_ROOT/completions"
    fish_add_path --global "$ARGC_COMPLETIONS_ROOT/bin"
    set -l argc_scripts
    for completion in "$ARGC_COMPLETIONS_ROOT"/completions/macos/*.sh "$ARGC_COMPLETIONS_ROOT"/completions/*.sh
        set -a argc_scripts (string replace -r '\.sh$' '' -- (path basename "$completion"))
    end
    if set -q argc_scripts[1]
        argc --argc-completions fish $argc_scripts | source
    end
end
