#!/bin/bash
# 保留仓库根目录入口，具体初始化流程在 scripts/setup.sh。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
exec /bin/bash "${REPO_ROOT}/scripts/setup.sh" "$@"
