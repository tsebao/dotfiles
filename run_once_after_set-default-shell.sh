#!/bin/bash
#
# 设置 zsh 为默认 shell — 仅首次运行
set -euo pipefail

ok()   { printf '\033[1;32m  ✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ⚠ %s\033[0m\n' "$*" >&2; }
log()  { printf '\033[1;34m==> %s\033[0m\n' "$*"; }
has()  { command -v "$1" >/dev/null 2>&1; }

ZSH_PATH="$(command -v zsh || true)"
[ -n "$ZSH_PATH" ] || exit 0

if [ "${SHELL##*/}" = "zsh" ]; then
    ok "默认 shell 已是 zsh"
    exit 0
fi

if ! has chsh; then
    warn "未发现 chsh，请手动执行：chsh -s $ZSH_PATH"
    exit 0
fi

SUDO=""
[ "$(id -u)" -ne 0 ] && has sudo && SUDO="sudo"

if [ -f /etc/shells ] && ! grep -qx "$ZSH_PATH" /etc/shells; then
    log "将 $ZSH_PATH 加入 /etc/shells"
    printf "%s\n" "$ZSH_PATH" | $SUDO tee -a /etc/shells >/dev/null 2>&1 || true
fi

log "切换默认 shell 为 zsh"
if chsh -s "$ZSH_PATH" 2>/dev/null; then
    ok "默认 shell 已设为 zsh（重新登录后生效）"
else
    warn "chsh 失败，请手动执行：chsh -s $ZSH_PATH"
fi
