#!/bin/bash
# Provision the separately maintained Neovim configuration without replacing local work.
set -euo pipefail

NVIM_REPO="https://github.com/yhshen93/astronvim_config.git"
NVIM_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

log_info() { printf '[INFO] %s\n' "$*"; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

usage() {
  cat <<'EOF'
用法: ./scripts/nvim.sh [--dry-run | --check]

缺失时克隆 yhshen93/astronvim_config 到 ${XDG_CONFIG_HOME:-~/.config}/nvim。
已有同源仓库直接复用，保留分支与本地修改；冲突目录会报错。
插件和 Mason 工具由首次启动 Neovim 时安装。

选项:
  -n, --dry-run   预览配置部署，不联网、不写入
      --check     只检查 Neovim 命令和配置仓库，不启动编辑器
  -h, --help      显示帮助
EOF
}

MODE=setup
for argument in "$@"; do
  case "$argument" in
    -h|--help) usage; exit 0 ;;
    -n|--dry-run|--check)
      if [[ "$MODE" != setup ]]; then
        log_error "--dry-run 和 --check 只能指定一个"
        exit 2
      fi
      if [[ "$argument" == --check ]]; then MODE=check; else MODE=dry-run; fi ;;
    *) log_error "未知参数: $argument"; usage >&2; exit 2 ;;
  esac
done

if ! command -v git >/dev/null 2>&1; then
  log_error "缺少 Git；请先安装 Xcode Command Line Tools"
  exit 1
fi
if [[ "$MODE" != dry-run ]] && ! command -v nvim >/dev/null 2>&1; then
  log_error "缺少 nvim；请先通过 ./setup.sh 安装 Brewfile 依赖"
  exit 1
fi

check_checkout() {
  local target="$1" target_path git_root origin_url
  if [[ ! -d "$target" || ! -f "$target/init.lua" ]]; then
    log_error "Neovim 配置未就绪，需包含 init.lua: $target"
    return 1
  fi
  target_path="$(cd "$target" && pwd -P)"
  if ! git_root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)"; then
    log_error "Neovim 配置不是 Git 工作区: $target"
    return 1
  fi
  git_root="$(cd "$git_root" && pwd -P)"
  if [[ "$git_root" != "$target_path" ]]; then
    log_error "Neovim 配置目录必须是独立 Git 仓库的根目录: $target"
    return 1
  fi
  origin_url="$(git -C "$target" config --local --get remote.origin.url || true)"
  origin_url="${origin_url%/}"
  origin_url="${origin_url%.git}"
  case "$origin_url" in
    https://github.com/yhshen93/astronvim_config|git@github.com:yhshen93/astronvim_config|ssh://git@github.com/yhshen93/astronvim_config) ;;
    *)
      log_error "Neovim 配置 origin 不匹配，预期仓库: $NVIM_REPO"
      return 1 ;;
  esac
}

if [[ -e "$NVIM_DIR" || -L "$NVIM_DIR" ]]; then
  if ! check_checkout "$NVIM_DIR"; then
    log_error "已保留现有路径，请检查后重新运行: $NVIM_DIR"
    exit 1
  fi
  if [[ "$MODE" == check ]]; then
    log_info "Neovim 命令正常: $(command -v nvim)"
    log_info "Neovim 配置仓库正常: $NVIM_DIR"
  else
    log_info "复用现有 Neovim 配置，保留分支和本地修改: $NVIM_DIR"
  fi
elif [[ "$MODE" == check ]]; then
  log_error "Neovim 配置缺失: ${NVIM_DIR}；运行 ./scripts/nvim.sh"
  exit 1
elif [[ "$MODE" == dry-run ]]; then
  log_info "[dry-run] 将克隆 $NVIM_REPO 到 $NVIM_DIR"
else
  log_info "克隆 Neovim 配置: $NVIM_REPO"
  mkdir -p "$(dirname "$NVIM_DIR")"
  git clone -- "$NVIM_REPO" "$NVIM_DIR"
  check_checkout "$NVIM_DIR"
  log_info "Neovim 配置已就绪: $NVIM_DIR"
fi

if [[ "$MODE" != check ]]; then
  log_info "首次启动 nvim 时将安装插件和 Mason 工具；默认语言运行时由 runtimes.sh 准备。"
fi
