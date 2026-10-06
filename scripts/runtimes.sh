#!/bin/bash
# Install user-wide defaults without changing macOS system binaries.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

log_info() { printf '[INFO] %s\n' "$*"; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

usage() {
  cat <<'EOF'
用法: ./scripts/runtimes.sh [--dry-run]

同步 zsh/mise 配置，通过 fnm 安装最新 Node LTS，通过 mise 安装最新稳定 Go/Python。
设置当前用户默认版本，保留旧版本；项目配置仍可覆盖默认版本。
Go 和 Python 没有官方 LTS 通道。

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
  log_error "此运行时安装脚本仅支持 macOS"
  exit 2
fi

if $DRY_RUN; then
  /bin/zsh "${SCRIPT_DIR}/sync.sh" --dry-run zsh mise
  log_info "[dry-run] 用 fnm ls-remote --lts --latest 查询最新 LTS，安装并设置 fnm default"
  log_info "[dry-run] 刷新 mise 版本查询，安装 go@latest / python@latest 对应的稳定版"
  log_info "[dry-run] 从新的 shell 运行 scripts/doctor.sh runtimes 验证默认路径和版本"
  exit 0
fi

# Standalone use also works from a shell that predates Homebrew initialization.
for brew_prefix in /opt/homebrew /usr/local; do
  if [[ -x "$brew_prefix/bin/brew" ]]; then
    export PATH="$brew_prefix/bin:$brew_prefix/sbin:$PATH"
    break
  fi
done
for manager in fnm mise; do
  if ! command -v "$manager" >/dev/null 2>&1; then
    log_error "缺少 ${manager}；请先通过 ./setup.sh 安装 Brewfile 依赖"
    exit 1
  fi
done

/bin/zsh "${SCRIPT_DIR}/sync.sh" zsh mise
# Use only global defaults, independent of the caller's project version files.
cd /

log_info "查询最新 Node.js LTS..."
node_version="$(fnm ls-remote --lts --latest | awk 'NR == 1 { print $1 }')"
if [[ ! "$node_version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  log_error "未能解析最新 Node LTS 版本: $node_version"
  exit 1
fi

log_info "查询最新 Go/Python 稳定版..."
# Resolve remotely each run instead of accepting an older installed 'latest'.
go_version="$(MISE_FETCH_REMOTE_VERSIONS_CACHE=0s mise latest go@latest)"
python_version="$(MISE_FETCH_REMOTE_VERSIONS_CACHE=0s mise latest python@latest)"
if [[ ! "$go_version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ || ! "$python_version" =~ ^3\.[0-9]+\.[0-9]+$ ]]; then
  log_error "未能解析稳定版本: Go=$go_version Python=$python_version"
  exit 1
fi

log_info "安装 Node ${node_version}、Go ${go_version}、Python ${python_version}..."
fnm install "$node_version"
mise install "go@$go_version" "python@$python_version"
fnm default "$node_version"
# configs/mise/config.toml declares latest; install refreshes the selected shims.
mise reshim

log_info "验证当前用户默认运行时..."
/bin/zsh "${SCRIPT_DIR}/doctor.sh" runtimes
log_info "运行时已就绪；现有终端请执行 exec zsh -l 或重新打开终端。"
