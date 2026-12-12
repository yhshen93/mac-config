#!/bin/bash
# 新 Mac 一键初始化，安装当时最新的 Node LTS 和 Go/Python 稳定版。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
BREWFILE="${REPO_ROOT}/Brewfile"

log_info() { printf '[INFO] %s\n' "$*"; }
log_skip() { printf '[SKIP] %s\n' "$*"; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

usage() {
  cat <<'EOF'
用法: ./setup.sh [--dry-run]
      ./scripts/setup.sh [--dry-run]

安装 Brewfile 软件、同步配置并安装 tmux / Sheldon / Yazi 插件。
安装并设置默认 Node LTS、Go/Python 最新稳定版；不配置公司认证。
缺失时克隆 Neovim 配置，已有同源仓库直接复用。

选项:
  -n, --dry-run   显示计划，不安装、不联网、不写入
  -h, --help      显示帮助
EOF
}

DRY_RUN=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    -n|--dry-run) DRY_RUN=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) log_error "未知参数: $1"; usage >&2; exit 2 ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  log_error "此初始化脚本仅支持 macOS"
  exit 2
fi

if $DRY_RUN; then
  log_info "[dry-run] 检查 Command Line Tools；缺失时提示运行 xcode-select --install"
  log_info "[dry-run] 先修复 zsh、Sheldon 和 Starship 配置链接，避免软件安装失败阻塞 shell 配置迁移"
  /bin/zsh "${SCRIPT_DIR}/sync.sh" --dry-run zsh sheldon starship
  log_info "[dry-run] 从 PATH、/opt/homebrew/bin/brew、/usr/local/bin/brew 查找 Homebrew，缺失时安装"
  log_info "[dry-run] 检查 ${BREWFILE}，仅在缺少依赖时添加并信任 tap、安装缺失软件，不主动升级"
  /bin/zsh "${SCRIPT_DIR}/sync.sh" --dry-run
  /bin/bash "${SCRIPT_DIR}/runtimes.sh" --dry-run
  /bin/bash "${SCRIPT_DIR}/nvim.sh" --dry-run
  log_info "[dry-run] 将 Homebrew zsh 注册为默认 shell（需要时使用 sudo / chsh）"
  log_info "[dry-run] 缺失时克隆 TPM，然后执行 ~/.tmux/plugins/tpm/bin/install_plugins"
  log_info "[dry-run] 执行 sheldon lock --update，更新失败时用 sheldon lock 安装缺失插件"
  log_info "[dry-run] 执行 ya pkg install，按 package.toml 安装 Yazi 插件"
  log_info "[dry-run] 执行 scripts/doctor.sh 验收"
  exit 0
fi

if ! xcode-select -p &>/dev/null; then
  log_error "未找到 Command Line Tools。请运行 xcode-select --install，安装完成后重新运行 ./setup.sh"
  exit 1
fi

# Repair links from the old repository layout even if package installation fails.
# These configurations only require the system zsh; Zed is synced after Bun installs.
log_info "先同步 shell 配置..."
/bin/zsh "${SCRIPT_DIR}/sync.sh" zsh sheldon starship

find_brew() {
  if command -v brew &>/dev/null; then
    command -v brew
  elif [[ -x /opt/homebrew/bin/brew ]]; then
    printf '%s\n' /opt/homebrew/bin/brew
  elif [[ -x /usr/local/bin/brew ]]; then
    printf '%s\n' /usr/local/bin/brew
  else
    return 1
  fi
}

if BREW="$(find_brew)"; then
  log_skip "Homebrew 已安装: $BREW"
else
  log_info "安装 Homebrew..."
  brew_installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  /bin/bash -c "$brew_installer"
  BREW="$(find_brew)"
fi
eval "$("$BREW" shellenv)"
brew_prefix="$("$BREW" --prefix)"

check_bundle() {
  HOMEBREW_NO_AUTO_UPDATE=1 "$BREW" bundle check --no-upgrade --verbose --file="$BREWFILE"
}

# 已满足依赖时无需写入 Homebrew，连列出 tap 都可能触发自动更新。
if bundle_status="$(check_bundle 2>&1)"; then
  log_skip "Brewfile 依赖已全部安装"
else
  lock_dir="$brew_prefix/var/homebrew/locks"
  if [[ -d "$lock_dir" && ! -w "$lock_dir" ]]; then
    printf '%s\n' "$bundle_status" >&2
    log_error "Homebrew 锁目录不可写: $lock_dir"
    log_error "请使用管理该 Homebrew 的账号安装 Brewfile 依赖，再重新运行 ./setup.sh"
    exit 1
  fi

  # Tap 只在 Brewfile 声明；旧版 Homebrew 没有 trust 命令时仅执行 tap。
  tap_list="$(HOMEBREW_NO_AUTO_UPDATE=1 "$BREW" bundle list --tap --file="$BREWFILE")"
  while IFS= read -r tap_name; do
    [[ -n "$tap_name" ]] || continue
    "$BREW" tap "$tap_name"
    if "$BREW" help trust &>/dev/null; then
      "$BREW" trust --tap "$tap_name"
    fi
  done <<< "$tap_list"

  log_info "通过 Brewfile 安装缺失软件..."
  "$BREW" bundle install --no-upgrade --file="$BREWFILE"
  check_bundle
fi

log_info "同步配置..."
/bin/zsh "${SCRIPT_DIR}/sync.sh"

log_info "安装默认语言运行时..."
/bin/bash "${SCRIPT_DIR}/runtimes.sh"

log_info "初始化 Neovim 配置..."
/bin/bash "${SCRIPT_DIR}/nvim.sh"

target_zsh="$brew_prefix/bin/zsh"
if [[ ! -x "$target_zsh" ]]; then
  log_error "未找到 Homebrew zsh: $target_zsh"
  exit 1
fi
# $SHELL in an existing terminal may still contain the previous login shell.
current_shell="$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | awk '$1 == "UserShell:" { print $2 }' || true)"
current_shell="${current_shell:-${SHELL:-}}"
if [[ "$current_shell" == "$target_zsh" ]]; then
  log_skip "zsh 已是默认 shell: $target_zsh"
else
  if ! grep -Fxq "$target_zsh" /etc/shells; then
    log_info "将 zsh 添加到 /etc/shells（需要 sudo）: $target_zsh"
    printf '%s\n' "$target_zsh" | sudo tee -a /etc/shells
  fi
  chsh -s "$target_zsh"
fi

TPM_DIR="$HOME/.tmux/plugins/tpm"
if [[ -d "$TPM_DIR" ]]; then
  log_skip "TPM 已安装"
else
  log_info "安装 TPM..."
  git clone https://github.com/tmux-plugins/tpm "$TPM_DIR"
fi
log_info "安装 tmux 插件..."
"$TPM_DIR/bin/install_plugins"

log_info "安装或更新 Sheldon 插件..."
if ! sheldon lock --update; then
  printf '[WARN] Sheldon 更新失败，尝试复用本地插件并安装缺失项。\n' >&2
  sheldon lock
fi

log_info "按 package.toml 安装 Yazi 插件..."
ya pkg install

log_info "检查初始化结果..."
/bin/zsh "${SCRIPT_DIR}/doctor.sh"
log_info "初始化完成！请重新打开终端以使配置生效。"
