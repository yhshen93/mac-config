#!/bin/zsh
set -uo pipefail
REPO_ROOT="${0:A:h:h}"
source "$REPO_ROOT/scripts/lib.sh"
TOOLS=()
for argument in "$@"; do
  case "$argument" in
    -h|--help)
      print -r -- "用法: doctor.sh [工具名...]"
      print -r -- "工具: ${ALL_TOOLS[*]}"
      print -r -- "无参数时还会检查完整 Brewfile；不安装软件或语言版本。"
      exit 0 ;;
    *) valid_tool "$argument" || { log_error "未知工具: $argument"; exit 2; }; TOOLS+=("$argument") ;;
  esac
done

FAILED=0
if (( ${#TOOLS} == 0 )); then
  TOOLS=("${ALL_TOOLS[@]}")
  brew_command="$(command -v brew || true)"
  if [[ -z "$brew_command" ]]; then
    for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
      if [[ -x "$candidate" ]]; then brew_command="$candidate"; break; fi
    done
  fi
  if [[ -z "$brew_command" ]] || ! HOMEBREW_NO_AUTO_UPDATE=1 "$brew_command" bundle check --file="$REPO_ROOT/Brewfile"; then
    log_error "Brewfile 依赖未全部安装"
    (( FAILED += 1 ))
  fi
fi

for tool in "${TOOLS[@]}"; do
  map_name="${TOOL_MAPS[$tool]}"
  typeset -A file_map
  file_map=("${(@Pkv)map_name}")
  for repo_source target in "${(@kv)file_map}"; do
    expected="$(source_path "$repo_source")"
    if [[ -f "$expected" ]] && is_valid_symlink "$target" "$expected"; then
      log_info "配置正常: $target"
    else
      log_error "配置未就绪: $target；运行 ./scripts/sync.sh $tool"
      (( FAILED += 1 ))
    fi
  done
  case "$tool" in
    tmux)
      if [[ ! -x "$HOME/.tmux/plugins/tpm/bin/install_plugins" ]]; then
        log_error "TPM 未安装；请运行 ./setup.sh"
        (( FAILED += 1 ))
      fi ;;
    zsh)
      for config in "$REPO_ROOT"/configs/zsh/{zshenv,zprofile,zshrc}; do
        /bin/zsh -n "$config" || (( FAILED += 1 ))
      done ;;
  esac
done
if (( FAILED )); then log_error "检查未通过: $FAILED 项"; exit 1; fi
log_info "检查通过；未要求安装任何默认 Node、Go 或 Python 版本。"
