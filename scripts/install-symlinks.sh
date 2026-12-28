#!/usr/bin/env bash
# Link tracked configs and portable fragments, preserving local settings in backups.
set -euo pipefail
check=false
if [[ $# == 1 && $1 == --check ]]; then
    check=true
elif [[ $# != 0 ]]; then
    echo "Usage: $0 [--check]" >&2
    exit 2
fi
drift=0
if ! $check; then
    for tool in python3 git; do
        command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
    done
fi
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

# Preserve conflicts, including dangling links, before installing one source.
link_item() {
    local source=$1 target=$2 backup
    if $check; then
        if [[ ! -L $target && ! -e $target ]]; then
            echo "Missing: $target"
        elif [[ -L $target && ! -e $target ]]; then
            echo "Dangling: $target"
        elif [[ ! -L $target || $(readlink -f "$target") != "$source" ]]; then
            echo "Wrong target: $target"
        else
            echo "OK: $target"
            return
        fi
        drift=1
        return
    fi
    mkdir -p "$(dirname "$target")"
    if [[ -L $target && $(readlink -f "$target") == "$source" ]]; then
        echo "Already linked: $target"
        return
    fi
    if [[ -e $target || -L $target ]]; then
        backup=$(mktemp -d "${target}.backup-XXXXXX")
        mv -- "$target" "$backup/original"
        echo "Backup: $backup/original"
    fi
    ln -s -- "$source" "$target"
    echo "Linked: $target"
}

# Migrate before linking so unsupported shell ownership fails without changing configs.
if ! $check; then python3 "$DOTFILES_DIR/scripts/migrate-shell.py"; fi
for item in "$DOTFILES_DIR/.config/"*; do
    link_item "$item" "$HOME/.config/$(basename "$item")"
done
link_item "$DOTFILES_DIR/shell/dotfiles.sh" "$HOME/.bashrc.d/dotfiles.sh"
link_item "$DOTFILES_DIR/git/developer.gitconfig" "$HOME/.config/git/developer.gitconfig"
if $check; then exit "$drift"; fi
echo 'Configuration installed. Open a new interactive shell to use the fragment.'
