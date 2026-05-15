#!/bin/bash
#
# 导入现有 shell 历史到 Atuin — 仅首次运行
set -euo pipefail

ok()   { printf '\033[1;32m  ✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ⚠ %s\033[0m\n' "$*" >&2; }
log()  { printf '\033[1;34m==> %s\033[0m\n' "$*"; }
has()  { command -v "$1" >/dev/null 2>&1; }

ATUIN_BIN=""
if has atuin; then
    ATUIN_BIN="atuin"
elif [ -x "$HOME/.local/bin/atuin" ]; then
    ATUIN_BIN="$HOME/.local/bin/atuin"
else
    exit 0
fi

log "导入 shell 历史到 Atuin"
if "$ATUIN_BIN" import auto >/dev/null 2>&1; then
    ok "历史已导入"
else
    warn "导入失败（可稍后手动：atuin import auto）"
fi
