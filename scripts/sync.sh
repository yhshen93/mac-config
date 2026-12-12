#!/bin/zsh
set -uo pipefail
REPO_ROOT="${0:A:h:h}"
source "$REPO_ROOT/scripts/lib.sh"

DRY_RUN=false
TOOLS=()
while (( $# )); do
  case "$1" in
    -n|--dry-run) DRY_RUN=true ;;
    -h|--help)
      print -r -- "用法: sync.sh [-n|--dry-run] [工具名...]"
      print -r -- "工具: ${ALL_TOOLS[*]}"
      exit 0 ;;
    *) valid_tool "$1" || { log_error "未知工具: $1"; exit 2; }; TOOLS+=("$1") ;;
  esac
  shift
done
(( ${#TOOLS} )) || TOOLS=("${ALL_TOOLS[@]}")

sync_file() {
  local source="$1" target="$2"
  if [[ ! -f "$source" ]]; then
    if ! $DRY_RUN || [[ "$source" != "$ZED_GENERATED" ]]; then
      log_error "源文件不存在: $source"
      return 1
    fi
  fi
  if is_valid_symlink "$target" "$source"; then
    log_info "已就绪: $target"
    return 0
  fi
  if [[ -d "$target" && ! -L "$target" ]]; then
    log_error "配置文件目标是目录，拒绝删除: $target"
    return 1
  fi
  if $DRY_RUN; then
    [[ ! -e "$target" && ! -L "$target" ]] || log_info "[dry-run] 将移除旧配置: $target"
    log_info "[dry-run] 将链接: $target -> $source"
    return 0
  fi
  mkdir -p "${target:h}" || return 1
  if [[ -e "$target" || -L "$target" ]]; then
    remove_target "$target" || return 1
  fi
  ln -s "$source" "$target" || return 1
  log_info "已链接: $target -> $source"
}

FAILED=0
for tool in "${TOOLS[@]}"; do
  case "$tool" in
    aerospace|alacritty|ghostty|lazygit|mise|sheldon|yazi|zed)
      config_dir="$HOME/.config/$tool"
      [[ "$tool" == yazi ]] && config_dir="${YAZI_DIR:a}"
      if ! prepare_config_directory "$config_dir"; then
        (( FAILED += 1 ))
        continue
      fi ;;
  esac
  if [[ "$tool" == zed ]]; then
    if $DRY_RUN; then
      log_info "[dry-run] 将合并 Zed 基础配置与本地设置: $ZED_GENERATED"
    elif ! "$REPO_ROOT/scripts/zed-settings.sh" refresh; then
      (( FAILED += 1 ))
      continue
    fi
  fi
  map_name="${TOOL_MAPS[$tool]}"
  typeset -A file_map
  file_map=("${(@Pkv)map_name}")
  for repo_source target in "${(@kv)file_map}"; do
    source="$(source_path "$repo_source")"
    if ! sync_file "$source" "$target"; then
      (( FAILED += 1 ))
    fi
  done
  if [[ "$tool" == ssh ]] && ! $DRY_RUN; then
    chmod 700 "$HOME/.ssh" || (( FAILED += 1 ))
  fi
done
(( FAILED == 0 )) || { log_error "同步失败项: $FAILED"; exit 1; }
