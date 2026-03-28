# =============================================================================
#  .zshrc — RunAI pod terminal configuration
# =============================================================================

# ── History ──────────────────────────────────────────────────────────────────
HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS

# ── Completions ───────────────────────────────────────────────────────────────
autoload -Uz compinit
compinit -C

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$HOME/.cache/zsh/compcache"

# ── Key bindings ──────────────────────────────────────────────────────────────
bindkey '^[[H'    beginning-of-line     # Home
bindkey '^[[F'    end-of-line           # End
bindkey '^[[3~'   delete-char           # Delete
bindkey '^[[1;5C' forward-word          # Ctrl+Right
bindkey '^[[1;5D' backward-word         # Ctrl+Left
bindkey '^H'      backward-delete-word  # Ctrl+Backspace
bindkey '^[[A' history-beginning-search-backward  # Up arrow
bindkey '^[[B' history-beginning-search-forward   # Down arrow

# ── Tool integrations (guarded — missing tools don't break the shell) ─────────
if command -v starship &>/dev/null; then eval "$(starship init zsh)"; fi
if command -v zoxide   &>/dev/null; then eval "$(zoxide init zsh)"; fi

if command -v fzf &>/dev/null; then
    source <(fzf --zsh 2>/dev/null) || true
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
    export FZF_DEFAULT_OPTS="--border --layout=reverse --height=40%"
fi

# ── Aliases ───────────────────────────────────────────────────────────────────
alias ..="cd .."
alias ...="cd ../.."
if command -v eza &>/dev/null; then
    alias ls="eza --icons"
    alias ll="eza -la --icons --git"
    alias la="eza -a --icons"
    alias lt="eza --tree --level=2 --icons"
fi
if command -v bat &>/dev/null; then
    alias cat="bat --paging=never"
    alias catp="bat"
fi

alias g="git"
alias gs="git status"
alias ga="git add"
alias gc="git commit"
alias gp="git push"
alias gll="git log --oneline --graph --decorate -20"
alias gd="git diff"

alias py="python3"
if command -v uv &>/dev/null; then
    alias pip="uv pip"
    alias venv="uv venv"
    alias uvr="uv run"
fi

if command -v harlequin &>/dev/null; then alias sql="harlequin"; fi
if command -v posting   &>/dev/null; then alias http="posting"; fi

# Yazi — cd to directory on exit
if command -v yazi &>/dev/null; then
    function y() {
        local tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
        yazi "$@" --cwd-file="$tmp"
        if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
            builtin cd -- "$cwd"
        fi
        rm -f -- "$tmp"
    }
fi

# ── Environment ───────────────────────────────────────────────────────────────
export PYTHONDONTWRITEBYTECODE=1
export UV_LINK_MODE=copy
