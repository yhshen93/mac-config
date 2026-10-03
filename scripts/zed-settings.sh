#!/bin/zsh
set -euo pipefail
REPO_ROOT="${0:A:h:h}"
source "$REPO_ROOT/scripts/lib.sh"
BASE_CONFIG="$REPO_ROOT/configs/zed/settings.json"
LOCAL_CONFIG="${ZED_SETTINGS_LOCAL:-$HOME/.config/zed/settings.local.json}"

case "${1:-refresh}" in
  refresh|ensure)
    command -v bun >/dev/null || { log_error "生成 Zed 配置需要 Bun；请先运行 setup.sh"; exit 1; }
    mkdir -p "${ZED_GENERATED:h}"
    temporary="$(mktemp "${ZED_GENERATED}.tmp.XXXXXX")"
    trap 'rm -f "$temporary"' EXIT
    bun "$REPO_ROOT/scripts/merge-jsonc.ts" "$BASE_CONFIG" "$LOCAL_CONFIG" "$temporary"
    mv "$temporary" "$ZED_GENERATED"
    log_info "已生成 Zed 设置: $ZED_GENERATED" ;;
  current)
    print -r -- "base: $BASE_CONFIG"
    print -r -- "local: $LOCAL_CONFIG"
    print -r -- "generated: $ZED_GENERATED" ;;
  -h|--help)
    print -r -- "用法: zed-settings [refresh|current]" ;;
  *) log_error "未知命令: $1"; exit 2 ;;
esac
