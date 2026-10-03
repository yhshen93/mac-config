#!/bin/zsh
set -uo pipefail
REPO_ROOT="${0:A:h:h}"
source "$REPO_ROOT/scripts/lib.sh"

DRY_RUN=false
FORCE=false
TOOLS=()
while (( $# )); do
  case "$1" in
    -n|--dry-run) DRY_RUN=true ;;
    -f|--force) FORCE=true ;;
    -h|--help)
      print -r -- "用法: collect.sh [-n|--dry-run] [-f|--force] [工具名...]"
      print -r -- "工具: ${ALL_TOOLS[*]}"
      print -r -- "只收集映射中的源配置；Zed 生成配置与所有本地覆盖文件不收集。"
      exit 0 ;;
    *) valid_tool "$1" || { log_error "未知工具: $1"; exit 2; }; TOOLS+=("$1") ;;
  esac
  shift
done
(( ${#TOOLS} )) || TOOLS=("${ALL_TOOLS[@]}")

collect_file() {
  local destination="$1" current="$2" answer temporary
  if [[ ! -f "$current" ]]; then
    log_warn "未找到配置，跳过: $current"
    return 0
  fi
  if cmp -s "$current" "$destination"; then
    log_info "内容相同: $destination"
    return 0
  fi
  if $DRY_RUN; then
    log_info "[dry-run] 将收集: $current -> $destination"
    return 0
  fi
  if [[ -e "$destination" ]] && ! $FORCE; then
    printf '覆盖 %s？[y/N] ' "$destination"
    IFS= read -r answer || answer=n
    [[ "$answer" == y || "$answer" == Y ]] || return 0
  fi
  mkdir -p "${destination:h}" || return 1
  temporary="$(mktemp "${destination}.collect.XXXXXX")" || return 1
  if ! cp -p "$current" "$temporary"; then
    rm -f "$temporary"
    return 1
  fi
  mv "$temporary" "$destination" || return 1
  log_info "已收集: $destination"
}

FAILED=0
for tool in "${TOOLS[@]}"; do
  if [[ "$tool" == zed ]]; then
    log_info "跳过 Zed 生成配置；请编辑 configs/zed/settings.json 或 settings.local.json"
    continue
  fi
  map_name="${TOOL_MAPS[$tool]}"
  typeset -A file_map
  file_map=("${(@Pkv)map_name}")
  for repo_source target in "${(@kv)file_map}"; do
    if ! collect_file "$(source_path "$repo_source")" "$target"; then
      (( FAILED += 1 ))
    fi
  done
done
(( FAILED == 0 )) || { log_error "收集失败项: $FAILED"; exit 1; }
