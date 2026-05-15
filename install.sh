#!/bin/bash
#
# 一键引导脚本 — 安装 chezmoi 并 apply dotfiles
#
# 用法：
#   curl -fsSL https://raw.githubusercontent.com/YOUR_USER/dotfiles/main/install.sh | bash
#   bash install.sh                     # 默认（自动检测网络）
#   bash install.sh --mirror URL        # 指定 GitHub 镜像
#   bash install.sh --no-mirror         # 强制直连
#
set -euo pipefail

# ---- 配置 ----
GITHUB_USER="tsebao"                    # GitHub 用户名
GITHUB_REPO="dotfiles"                  # 仓库名
# 默认使用 ghfast.top 公共加速，可通过环境变量 GITHUB_MIRROR 覆盖
DEFAULT_MIRROR="${GITHUB_MIRROR:-https://ghfast.top}"

# ---- 日志 ----
log()  { printf '\033[1;34m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m  ✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ⚠ %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31m  ✗ %s\033[0m\n' "$*" >&2; exit 1; }
has()  { command -v "$1" >/dev/null 2>&1; }

# ---- 参数解析 ----
MIRROR=""
NO_MIRROR=0

while [ $# -gt 0 ]; do
    case "$1" in
        --mirror)   MIRROR="${2:-}"; [ -n "$MIRROR" ] || die "--mirror 需要 URL"; shift 2 ;;
        --no-mirror) NO_MIRROR=1; shift ;;
        *)          shift ;;
    esac
done

# ---- 网络检测 ----
setup_mirror() {
    [ "$NO_MIRROR" -eq 1 ] && return

    # 先测试直连
    if curl -fsSL --max-time 5 -o /dev/null "https://github.com" 2>/dev/null; then
        ok "GitHub 直连可用"
        return
    fi

    # 直连不通，尝试镜像
    local test_mirror="${MIRROR:-$DEFAULT_MIRROR}"
    log "GitHub 直连不通，尝试镜像：$test_mirror"

    if curl -fsSL --max-time 5 -o /dev/null "$test_mirror/" 2>/dev/null; then
        MIRROR="$test_mirror"
        ok "镜像可用：$MIRROR"
    else
        die "GitHub 不可达且镜像不可用：$test_mirror"
    fi
}

# 改写 GitHub URL
github_url() {
    local url="$1"
    if [ -z "$MIRROR" ]; then
        printf '%s' "$url"
    else
        # 支持 ghfast.top 格式：mirror/https://github.com/...
        printf '%s/%s' "$MIRROR" "$url"
    fi
}

# ---- 安装基础依赖 ----
install_prerequisites() {
    local missing=()
    has git  || missing+=(git)
    has zsh  || missing+=(zsh)

    [ ${#missing[@]} -eq 0 ] && { ok "依赖齐全（git, zsh）"; return; }

    log "安装依赖：${missing[*]}"

    local SUDO=""
    [ "$(id -u)" -ne 0 ] && has sudo && SUDO="sudo"

    if [ "$(uname -s)" = "Darwin" ]; then
        # macOS
        if ! has brew; then
            log "安装 Homebrew"
            /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
                || die "Homebrew 安装失败"
            if   [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
            elif [ -x /usr/local/bin/brew    ]; then eval "$(/usr/local/bin/brew shellenv)"
            fi
        fi
        brew install "${missing[@]}"
    elif has apt-get; then
        DEBIAN_FRONTEND=noninteractive $SUDO apt-get update -y >/dev/null
        DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y "${missing[@]}"
    elif has dnf; then
        $SUDO dnf install -y "${missing[@]}"
    elif has yum; then
        $SUDO yum install -y "${missing[@]}"
    elif has pacman; then
        $SUDO pacman -Sy --needed --noconfirm "${missing[@]}"
    elif has apk; then
        $SUDO apk add --no-cache "${missing[@]}"
    elif has zypper; then
        $SUDO zypper --non-interactive install "${missing[@]}"
    else
        die "缺少 ${missing[*]} 且未找到包管理器，请手动安装"
    fi

    # 验证
    for cmd in "${missing[@]}"; do
        has "$cmd" || die "$cmd 安装后仍不可用"
    done
    ok "依赖已安装：${missing[*]}"
}

# ---- 安装 chezmoi ----
install_chezmoi() {
    if has chezmoi; then
        ok "chezmoi 已存在"
        return
    fi

    log "安装 chezmoi"
    local bin_dir="$HOME/.local/bin"
    mkdir -p "$bin_dir"

    # 直接下载二进制（比安装脚本更可靠，支持断点续传）
    local os arch
    os="$(uname -s | tr '[:upper:]' '[:lower:]')"
    arch="$(uname -m)"
    case "$arch" in
        x86_64)  arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
    esac

    local version
    local releases_url
    releases_url="$(github_url "https://github.com/twpayne/chezmoi/releases/latest")"
    version="$(curl -fsSI --retry 3 --max-time 10 "$releases_url" 2>/dev/null \
        | grep -i '^location:' | grep -o 'tag/[^[:space:]]*' | sed 's|tag/||')"
    [ -n "$version" ] || die "无法获取 chezmoi 版本"
    local ver_num="${version#v}"

    local download_url
    download_url="$(github_url "https://github.com/twpayne/chezmoi/releases/download/${version}/chezmoi_${ver_num}_${os}_${arch}.tar.gz")"

    local tmpfile="/tmp/chezmoi_download.tar.gz"
    log "下载 chezmoi $version ($os/$arch)"
    # 删除可能存在的不完整文件，确保干净下载
    rm -f "$tmpfile"
    # --retry 会在超时/断开时自动重试，每次从头开始
    curl -fSL --retry 10 --retry-delay 2 --retry-all-errors \
        --connect-timeout 10 -o "$tmpfile" "$download_url" \
        || die "chezmoi 下载失败，请检查网络后重新执行"

    tar -xzf "$tmpfile" -C "$bin_dir" chezmoi \
        || die "chezmoi 解压失败（文件可能损坏，删除 $tmpfile 后重试）"
    chmod +x "$bin_dir/chezmoi"
    rm -f "$tmpfile"

    export PATH="$bin_dir:$PATH"
    has chezmoi || die "chezmoi 安装失败"
    ok "chezmoi 已安装"
}

# ---- 主流程 ----
main() {
    log "开始引导环境"

    # 确保最基本的 curl 存在（后面所有下载都依赖它）
    has curl || die "请先安装 curl"

    setup_mirror

    # 安装基础依赖（git, zsh, curl）
    install_prerequisites
    install_chezmoi

    # 初始化并 apply
    local repo_url
    if [ -n "$MIRROR" ]; then
        repo_url="$(github_url "https://github.com/${GITHUB_USER}/${GITHUB_REPO}.git")"
    else
        repo_url="https://github.com/${GITHUB_USER}/${GITHUB_REPO}.git"
    fi

    log "chezmoi init --apply"

    # 预写配置文件，避免 chezmoi init 交互（管道执行时 stdin 不可用）
    local chezmoi_config="$HOME/.config/chezmoi/chezmoi.toml"
    if [ ! -f "$chezmoi_config" ]; then
        mkdir -p "$(dirname "$chezmoi_config")"
        cat > "$chezmoi_config" << TOML
[data]
    email = "${CHEZMOI_EMAIL:-tsebao@users.noreply.github.com}"
    name = "${CHEZMOI_NAME:-bao}"
    github_mirror = "${MIRROR:-https://ghfast.top}"
TOML
    fi

    chezmoi init --apply "$repo_url"

    printf '\n\033[1;32m✅ 完成！\033[0m 开启新会话或执行：\033[1;34mexec zsh\033[0m\n'
}

main "$@"
