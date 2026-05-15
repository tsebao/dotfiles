# dotfiles

使用 [chezmoi](https://chezmoi.io) 管理的个人配置文件。

## 一键安装

```bash
# 海外 / 可直连 GitHub
bash install.sh

# 中国大陆（默认自动走 ghfast.top 加速）
bash install.sh

# 自定义镜像
GITHUB_MIRROR=https://your-mirror.example.com bash install.sh
```

## 包含什么

| 工具 | 用途 |
|------|------|
| **Zim** | Zsh 插件管理（轻量、快速） |
| **Starship** | 跨 shell prompt（Rust，极快） |
| **Atuin** | Shell 历史搜索（本地模式） |

## 日常使用

```bash
chezmoi edit ~/.zshrc   # 编辑
chezmoi diff            # 看差异
chezmoi apply           # 应用
chezmoi update          # 同步远程变更
```

## 新机器

```bash
chezmoi init --apply tsebao
```
