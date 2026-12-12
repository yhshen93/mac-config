#!/bin/zsh
set -uo pipefail
REPO_ROOT="${0:A:h:h}"
source "$REPO_ROOT/scripts/lib.sh"
TOOLS=()
for argument in "$@"; do
  case "$argument" in
    -h|--help)
      print -r -- "用法: doctor.sh [工具名...]"
      print -r -- "工具: ${ALL_TOOLS[*]} runtimes nvim"
      print -r -- "无参数时还会检查完整 Brewfile、默认运行时和 Neovim 配置；不安装软件或语言版本。"
      exit 0 ;;
    runtimes|nvim) TOOLS+=("$argument") ;;
    *) valid_tool "$argument" || { log_error "未知工具: $argument"; exit 2; }; TOOLS+=("$argument") ;;
  esac
done

FAILED=0
if (( ${#TOOLS} == 0 )); then
  TOOLS=("${ALL_TOOLS[@]}" runtimes nvim)
  brew_command="$(command -v brew || true)"
  if [[ -z "$brew_command" ]]; then
    for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
      if [[ -x "$candidate" ]]; then brew_command="$candidate"; break; fi
    done
  fi
  if [[ -z "$brew_command" ]] || ! HOMEBREW_NO_AUTO_UPDATE=1 "$brew_command" bundle check --no-upgrade --file="$REPO_ROOT/Brewfile"; then
    log_error "Brewfile 依赖未全部安装"
    (( FAILED += 1 ))
  fi
fi

check_runtimes() {
  local environment_name
  local -a runtime_environment=(
    "HOME=$HOME" "USER=${USER:-}" "LOGNAME=${LOGNAME:-}"
    "SHELL=/bin/zsh" "PATH=/usr/bin:/bin:/usr/sbin:/sbin"
    "MISE_OFFLINE=1" "MISE_AUTO_INSTALL=0" "MISE_EXEC_AUTO_INSTALL=0"
    "MISE_NOT_FOUND_AUTO_INSTALL=0" "GOTOOLCHAIN=local" "PYTHONDONTWRITEBYTECODE=1"
  )
  # Keep custom data directories, but discard inherited project selections and
  # active runtime paths. A fresh login shell must find the user-wide defaults.
  for environment_name in XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME FNM_DIR MISE_DATA_DIR; do
    if (( ${+parameters[$environment_name]} )); then
      runtime_environment+=("$environment_name=${(P)environment_name}")
    fi
  done
  (
    cd "$HOME" || return 1
    /usr/bin/env -i "${runtime_environment[@]}" /bin/zsh -l <<'RUNTIME_CHECK'
set -uo pipefail
failures=0
python_ready=0
for command_name in node npm go python3; do
  command_path="$(command -v "$command_name" 2>/dev/null)"
  if [[ -z "$command_path" ]]; then
    print -r -- "[ERROR] 运行时命令不可用: $command_name"
    (( failures += 1 ))
    continue
  fi
  if [[ "$command_name" == go ]]; then
    version_output="$("$command_path" version 2>&1)"
  else
    version_output="$("$command_path" --version 2>&1)"
  fi
  if (( $? )); then
    print -r -- "[ERROR] 运行时无法执行: $command_name ($command_path): $version_output"
    (( failures += 1 ))
    continue
  fi
  print -r -- "[INFO] $command_name: $version_output ($command_path)"
  [[ "$command_name" == python3 ]] && python_ready=1
done
if (( python_ready )); then
  if ! python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)'; then
    print -r -- "[ERROR] Python 版本过旧；Mason 工具需要 Python >= 3.10"
    (( failures += 1 ))
  fi
  if pip_output="$(python3 -m pip --version 2>&1)"; then
    print -r -- "[INFO] Python pip: $pip_output"
  else
    print -r -- "[ERROR] Python pip 不可用: $pip_output"
    (( failures += 1 ))
  fi
  if python3 -c 'import venv, ensurepip'; then
    print -r -- "[INFO] Python venv / ensurepip 可用"
  else
    print -r -- "[ERROR] Python venv / ensurepip 不可用"
    (( failures += 1 ))
  fi
fi
(( failures == 0 ))
RUNTIME_CHECK
  )
}

for tool in "${TOOLS[@]}"; do
  if [[ "$tool" == nvim ]]; then
    if ! /bin/bash "$REPO_ROOT/scripts/nvim.sh" --check; then
      log_error "Neovim 配置未就绪；运行 ./scripts/nvim.sh 后重新检查"
      (( FAILED += 1 ))
    fi
    continue
  fi
  if [[ "$tool" == runtimes ]]; then
    log_info "检查新登录 shell 中的用户默认运行时（不联网、不安装）"
    if ! check_runtimes; then
      log_error "默认运行时未就绪；运行 ./scripts/runtimes.sh 后重新检查"
      (( FAILED += 1 ))
    fi
    continue
  fi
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
    yazi)
      for command_name in yazi ya; do
        if ! command -v "$command_name" >/dev/null; then
          log_error "缺少 $command_name；请通过 Homebrew 安装 yazi"
          (( FAILED += 1 ))
        fi
      done
      if [[ ! -f "$YAZI_DIR/plugins/git.yazi/main.lua" ]]; then
        log_error "Yazi Git 插件未安装；同步配置后运行 ya pkg install"
        (( FAILED += 1 ))
      fi ;;
    zsh)
      for config in "$REPO_ROOT"/configs/zsh/{zshenv,zprofile,zshrc}; do
        /bin/zsh -n "$config" || (( FAILED += 1 ))
      done ;;
  esac
done
if (( FAILED )); then log_error "检查未通过: $FAILED 项"; exit 1; fi
log_info "检查通过；未安装或修改软件、配置及语言版本。"
