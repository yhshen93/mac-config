# mac-config

个人 MacBook 的新机初始化与配置仓库。`Brewfile` 声明软件，`configs/` 保存配置源文件，`scripts/` 负责安装、同步、收集和检查。

## 新机初始化

先准备 Git 和 Xcode Command Line Tools；全新 macOS 可运行 `xcode-select --install`，完成系统安装提示后再克隆仓库。克隆到一个长期保留的位置，配置会通过符号链接引用它。

```bash
git clone https://github.com/yhshen93/mac-config.git ~/mac-config
cd ~/mac-config

# 预览安装与配置操作
./setup.sh --dry-run

# 执行初始化
./setup.sh
```

根目录的 `setup.sh` 是兼容入口，实际调用 `scripts/setup.sh`。初始化只支持 macOS，依次完成：

1. 先同步 zsh、Sheldon 和 Starship 配置，修复旧布局留下的链接。
2. 检查并安装 Homebrew，识别 Apple Silicon 或 Intel 的安装路径。
3. 从 `Brewfile` 读取 tap 和软件声明，安装并检查依赖。
4. 将其余配置源文件逐个链接到用户目录，直接移除需要替换的旧配置，不创建备份。
5. 将 Homebrew zsh 注册为默认 shell。
6. 安装 TPM 及 `.tmux.conf` 声明的插件，准备 Sheldon 插件。
7. 运行 `doctor` 检查安装与配置结果。

安装 Homebrew 等步骤可能需要系统密码，首次使用应用仍需自行完成登录和 macOS 权限授权。完成后重新打开终端。

这是新机 bootstrap 流程；现有机器升级仓库、处理运行中的 tmux 会话或迁移旧目录布局，需要先检查当前配置。

## 软件与运行时

软件清单以 [Brewfile](Brewfile) 为准，包含现有终端、编辑器、窗口管理工具，以及通用 CLI 和 AI 工具。字体只安装 JetBrains Mono Nerd Font。Bifrost、Zellij 和 OpenCode 不在安装与配置管理范围内。

Alacritty 不再通过 Homebrew 安装；仓库保留其配置供手动安装时使用。已通过 Homebrew 安装的旧版本可用 `brew uninstall --cask alacritty` 移除。

保留 fnm，并引入 `mise`；仓库中的 `mise` 工具列表为空。初始化不会安装或选择默认 Node.js、Go、Python 版本，按项目需要自行配置。个人仓库不配置公司认证。

Neovim 软件由 Brewfile 安装，编辑器配置可自行参考现有的 [AstroNvim 配置仓库](https://github.com/ChrisShen93/astronvim_config)。初始化不会自动克隆它或覆盖 `~/.config/nvim`。

## 目录结构

```text
mac-config/
├── Brewfile
├── setup.sh                    # 兼容入口
├── scripts/
│   ├── setup.sh                # 新机初始化
│   ├── lib.sh                  # 共享函数与工具映射
│   ├── sync.sh                 # 仓库 → 用户目录
│   ├── collect.sh              # 用户目录 → 仓库
│   ├── doctor.sh               # 只读检查
│   ├── zed-settings.sh         # Zed 配置生成入口
│   └── merge-jsonc.ts          # 基础配置与本地覆盖合并
└── configs/
    ├── zsh/
    ├── git/
    ├── ssh/
    ├── tmux/
    ├── sheldon/
    ├── starship/
    ├── alacritty/
    ├── ghostty/
    ├── aerospace/
    ├── lazygit/
    ├── mise/
    └── zed/
```

工具名与文件映射在 `scripts/lib.sh` 中统一维护，各命令的 `--help` 可查看支持的工具。

## 日常配置管理

```bash
# 查看同步操作，不写入文件
./scripts/sync.sh --dry-run

# 同步全部配置，或只同步指定工具
./scripts/sync.sh
./scripts/sync.sh zsh tmux

# 只读检查全部配置，或只检查指定工具
./scripts/doctor.sh
./scripts/doctor.sh zsh tmux

# 预览将从本机收集的配置
./scripts/collect.sh --dry-run

# 收集指定工具；-f 跳过覆盖确认
./scripts/collect.sh zsh tmux
./scripts/collect.sh -f zsh tmux
```

`sync` 按文件创建链接，正确的现有链接会跳过。需要替换的普通文件或其他链接会直接移除，不创建备份；移除链接不会删除其目标。若文件目标意外为真实目录，同步会报错并保留该目录。普通配置通过链接编辑后会直接反映在仓库中，可用 `git diff` 检查。

对于旧版留下的 Sheldon、Alacritty、Ghostty 等目录链接，`sync` 会先将目录内已有内容复制到本机真实目录，再移除旧链接并同步声明的文件，保留未管理的内容。原链接指向的目录保持不变。

`collect` 只收集映射表声明的配置文件，不扫描整个用户目录或应用数据目录。Zed 生成配置不能反向收集，应直接修改基础配置或本地覆盖。提交前检查差异，避免将本机路径、认证信息写进配置源文件。

`doctor` 无参数时检查完整 Brewfile 和全部配置链接；指定工具时只检查所选配置及相关检查项。发现缺失或错误时返回非零状态，不会自动修复。

## 本地覆盖

机器专属设置保留在用户目录，不提交到仓库：

| 文件 | 用途 |
| --- | --- |
| `~/.gitconfig.local` | Git 身份、凭据助手等本机设置 |
| `~/.ssh/config.local` | SSH identity、主机别名等本机设置 |
| `~/.zshenv.local` | 本机环境变量；包含秘密时使用 `chmod 600` |
| `~/.zprofile.local` | 登录 shell 设置，例如 Homebrew 镜像 |
| `~/.zshrc.local` | 本机交互式 shell 设置 |
| `~/.config/zed/settings.local.json` | Zed 本机设置，支持 JSONC |

仓库中的 `*.local.example` 仅提供参考，不会自动复制或覆盖本机文件。SSH 基础配置不指定私人密钥；如果使用 `~/.ssh/github` 等非默认名称的密钥，请参考 `configs/ssh/config.local.example` 手动创建 `~/.ssh/config.local`，或在已有本地文件中添加对应主机的 `IdentityFile`。保留已有配置，按需要合并模板内容。

Zed 使用 `configs/zed/settings.json` 作为基础配置，与本地覆盖递归合并；对象字段递归合并，数组和标量由本地值替换。生成文件默认位于 `~/.local/state/mac-config/zed/settings.json`，用户的 Zed 配置链接到该文件。

```bash
# 查看参与合并的文件路径
./scripts/zed-settings.sh current

# 修改基础配置或本地覆盖后重新生成
./scripts/zed-settings.sh refresh
```

`sync zed` 也会重新生成配置。生成文件、本地覆盖、Zed prompts 数据库和其他应用运行数据不纳入版本控制；不要直接编辑生成文件。

## 从旧布局更新

配置源文件已统一移动到 `configs/`。旧版生成的符号链接可能仍指向根目录旧文件或旧的整个配置目录；这些链接不会随 Git 中的文件移动自动更新。

更新后先运行 `sync --dry-run` 和 `doctor`，确认旧链接与冲突，再运行 `sync` 重新链接。同步会直接替换受管理的旧配置；需要长期保留的机器专属设置应放入上述本地覆盖文件。尤其不要将真实配置永久链接到随后会删除的开发 worktree，也不要直接删除仍被符号链接引用的仓库目录。

如果提示符或插件消失，先修复 shell 配置，再安装插件，无需重新安装全部软件：

```bash
./scripts/sync.sh zsh sheldon starship
zsh -lc 'sheldon lock'
./scripts/doctor.sh zsh sheldon starship
exec zsh -l
```

`.zshenv` 为登录和非登录 shell 提供 Homebrew 命令路径，`.zprofile` 完成登录环境初始化，`.zshrc` 加载交互插件与提示符。
