#!/bin/zsh
# Shared configuration mappings. Callers set REPO_ROOT before sourcing this file.

: "${REPO_ROOT:?REPO_ROOT must be set}"
STATE_DIR="${MAC_CONFIG_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/mac-config}"
ZED_GENERATED="$STATE_DIR/zed/settings.json"

log_info() { print -r -- "[INFO] $*"; }
log_warn() { print -r -- "[WARN] $*" >&2; }
log_error() { print -r -- "[ERROR] $*" >&2; }

typeset -A ZSH_MAP GIT_MAP SSH_MAP TMUX_MAP SHELDON_MAP STARSHIP_MAP
typeset -A ALACRITTY_MAP GHOSTTY_MAP AEROSPACE_MAP LAZYGIT_MAP ZED_MAP MISE_MAP
ZSH_MAP=(
  configs/zsh/zshenv "$HOME/.zshenv"
  configs/zsh/zprofile "$HOME/.zprofile"
  configs/zsh/zshrc "$HOME/.zshrc"
)
GIT_MAP=(configs/git/gitconfig "$HOME/.gitconfig")
SSH_MAP=(configs/ssh/config "$HOME/.ssh/config")
TMUX_MAP=(configs/tmux/tmux.conf "$HOME/.tmux.conf")
SHELDON_MAP=(configs/sheldon/plugins.toml "$HOME/.config/sheldon/plugins.toml")
STARSHIP_MAP=(configs/starship/starship.toml "$HOME/.config/starship.toml")
ALACRITTY_MAP=(
  configs/alacritty/alacritty.toml "$HOME/.config/alacritty/alacritty.toml"
  configs/alacritty/catppuccin-frappe.toml "$HOME/.config/alacritty/catppuccin-frappe.toml"
)
GHOSTTY_MAP=(
  configs/ghostty/config "$HOME/.config/ghostty/config"
  configs/ghostty/themes/catppuccin-frappe "$HOME/.config/ghostty/themes/catppuccin-frappe"
)
AEROSPACE_MAP=(configs/aerospace/aerospace.toml "$HOME/.config/aerospace/aerospace.toml")
LAZYGIT_MAP=(configs/lazygit/config.yml "$HOME/.config/lazygit/config.yml")
ZED_MAP=(
  "$ZED_GENERATED" "$HOME/.config/zed/settings.json"
  scripts/zed-settings.sh "$HOME/.local/bin/zed-settings"
)
MISE_MAP=(configs/mise/config.toml "$HOME/.config/mise/config.toml")

typeset -A TOOL_MAPS
TOOL_MAPS=(
  zsh ZSH_MAP git GIT_MAP ssh SSH_MAP tmux TMUX_MAP sheldon SHELDON_MAP
  starship STARSHIP_MAP alacritty ALACRITTY_MAP ghostty GHOSTTY_MAP
  aerospace AEROSPACE_MAP lazygit LAZYGIT_MAP zed ZED_MAP mise MISE_MAP
)
ALL_TOOLS=("${(@ok)TOOL_MAPS}")

valid_tool() { (( ${ALL_TOOLS[(Ie)$1]} )); }

source_path() {
  if [[ "$1" == /* ]]; then print -r -- "$1"; else print -r -- "$REPO_ROOT/$1"; fi
}

is_valid_symlink() {
  local target="$1" expected="$2"
  [[ -L "$target" && "${target:A}" == "${expected:A}" ]]
}

# Keep the original file or link, including dangling links, beside its destination.
backup_target() {
  local target="$1" backup_dir
  backup_dir="$(mktemp -d "${target}.bak.XXXXXX")" || return 1
  if ! mv "$target" "$backup_dir/original"; then
    rmdir "$backup_dir"
    return 1
  fi
  log_info "备份: $target -> $backup_dir/original"
}

# Old setup versions linked whole application directories. Materialize their
# contents first so per-file writes cannot follow a link into the old checkout.
prepare_config_directory() {
  local directory="$1" temporary
  [[ -L "$directory" ]] || return 0
  if $DRY_RUN; then
    log_info "[dry-run] 将保留目录内容并备份旧目录链接: $directory"
    return 0
  fi
  temporary="$(mktemp -d "${directory}.migrate.XXXXXX")" || return 1
  if [[ -d "$directory" ]]; then
    if ! cp -pR "$directory/." "$temporary/"; then
      log_error "目录复制失败，原链接保持不变；临时副本: $temporary"
      return 1
    fi
  elif [[ -e "$directory" ]]; then
    log_error "目录链接指向普通文件: $directory"
    rmdir "$temporary"
    return 1
  fi
  backup_target "$directory" || return 1
  mv "$temporary" "$directory"
}
