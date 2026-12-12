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
3. 检查 `Brewfile` 依赖。缺少依赖时添加并信任清单中的 tap，安装缺失软件并复查。
4. 将其余配置源文件逐个链接到用户目录，直接移除需要替换的旧配置，不创建备份。
5. 通过 fnm 安装当时最新的 Node.js LTS，通过 mise 安装当时最新稳定版 Go 和 Python，设置为当前用户的默认运行时。
6. 将 AstroNvim 配置仓库克隆到 Neovim 配置目录，或复用已有的同源仓库。
7. 将 Homebrew zsh 注册为默认 shell。
8. 安装 TPM 及 `.tmux.conf` 声明的插件，准备 Sheldon 插件，并按 `package.toml` 安装 Yazi 插件。
9. 运行 `doctor` 检查软件、配置及运行时结果。

安装 Homebrew 等步骤可能需要系统密码，首次使用应用仍需自行完成登录和 macOS 权限授权。完成后重新打开终端。

这是新机 bootstrap 流程；现有机器升级仓库、处理运行中的 tmux 会话或迁移旧目录布局，需要先检查当前配置。

## 软件与运行时

软件清单以 [Brewfile](Brewfile) 为准，包含现有终端、编辑器、窗口管理工具，以及通用 CLI 和 AI 工具。字体只安装 JetBrains Mono Nerd Font。Bifrost、Zellij 和 OpenCode 不在安装与配置管理范围内。

setup 和 doctor 使用 `brew bundle check --no-upgrade` 检查安装状态。依赖齐全时，setup 跳过 Homebrew 更新和安装。需要补装时使用 `brew bundle install --no-upgrade`，不主动升级已有软件。若提示 Homebrew 锁目录不可写，请使用管理该 Homebrew 的账号在仓库目录执行 `brew bundle install --no-upgrade`，再切回当前账号运行 `./setup.sh`。

Alacritty 不再通过 Homebrew 安装；仓库保留其配置供手动安装时使用。已通过 Homebrew 安装的旧版本可用 `brew uninstall --cask alacritty` 移除。

Node.js 由 fnm 管理，Go 和 Python 由 mise 管理。Node.js 使用最新 LTS；Go 和 Python 没有官方 LTS 发布通道，因此使用各自最新稳定版，不选择预发布版本。`configs/mise/config.toml` 用 `latest` 声明 Go 和 Python，安装逻辑在 `scripts/runtimes.sh` 中维护。

每次执行 setup 或运行时安装脚本都会查询当时的最新版本，安装缺失版本，并更新当前用户的默认版本；已经安装的旧版本会保留。重复运行可能升级默认运行时，不会自动安装项目的 npm、Go 或 Python 依赖。普通 shell 启动只加载已安装版本，不下载或更新运行时。项目自己的 `.node-version`、`.nvmrc` 或 mise 配置仍可覆盖全局默认版本。macOS 自带的 `/usr/bin/python3` 等系统文件保持不变。个人仓库不配置公司认证。

现有机器可只同步相关配置并安装运行时，无需重新执行全部 bootstrap：

```bash
./scripts/sync.sh zsh mise
./scripts/runtimes.sh --dry-run
./scripts/runtimes.sh
./scripts/doctor.sh runtimes
exec zsh -l
```

`--dry-run` 只展示计划，不联网解析最新版本，也不安装或更改默认版本。完成后重新打开终端，或执行 `exec zsh -l` 让当前 shell 使用更新后的默认版本。

Neovim 软件由 Brewfile 安装。setup 在运行时准备完成后，通过 `scripts/nvim.sh` 将 [AstroNvim 配置仓库](https://github.com/yhshen93/astronvim_config) 克隆到 `${XDG_CONFIG_HOME:-$HOME/.config}/nvim`，默认即 `~/.config/nvim`。新克隆使用 HTTPS，无需预先配置 GitHub SSH 密钥；配置保留为独立 Git 仓库，不由 `sync` 或 `collect` 管理。

已有同源 Git 仓库会直接复用，包括使用 SSH origin 的仓库，并保留当前分支、提交和未提交修改。脚本不会自动 pull、reset 或覆盖文件。已有目录或链接无法确认为该配置仓库时会报错并保留原内容，需要自行处理冲突后重试。

```bash
# 只预览 Neovim 配置初始化；不联网、不写入
./scripts/nvim.sh --dry-run

# 单独初始化或复用配置仓库
./scripts/nvim.sh

# 只读检查 Neovim 命令、配置入口和仓库来源
./scripts/nvim.sh --check
./scripts/doctor.sh nvim
```

修改配置部署逻辑后，可运行 `./tests/nvim-setup.sh`。测试使用临时 Git 仓库离线验证新克隆、已有修改保留、仓库来源和路径冲突，不会启动 Neovim 或修改本机配置。

运行时安装为 Mason 提供 `node`、`npm`、`go`、`python3` 及 Python 的 pip、venv 支持。setup 准备软件、运行时和配置仓库；Neovim 插件、LSP、格式化器和调试器由首次启动 Neovim 时的配置流程安装。完成 setup 后重新打开终端并运行 `nvim`；已有 AstroNvim 配置的机器可执行 `:MasonToolsInstall` 重试缺失工具。

## 终端与文件管理

### Zsh

`.zshenv` 为登录和非登录 zsh 提供 Homebrew、fnm 默认 Node 和 mise shims 的命令路径。`.zprofile` 完成登录环境初始化。`.zshrc` 保留 fnm 的目录切换功能，默认跳过 `mise activate zsh`。Go 和 Python 仍可通过 shims 调用。如需在切换目录时自动加载 mise 环境变量，可参考 [zshrc.local.example](configs/zsh/zshrc.local.example) 在本机启用。

setup 执行 `sheldon lock --update` 更新插件。更新失败时会发出警告，再执行 `sheldon lock` 复用本地插件并安装缺失项。若仍失败，初始化会停止。

Sheldon 的启动脚本缓存于 `${XDG_CACHE_HOME:-$HOME/.cache}/mac-config/sheldon.zsh`。配置、锁文件或 Sheldon 程序更新后，下次启动会重新生成。自定义 Sheldon 路径或 profile 时直接调用 Sheldon。补全系统在首次启动和每隔 24 小时检查一次，按 Zsh 版本分别保存并编译补全缓存。运行 `./tests/zsh-startup.sh` 可用本机 Sheldon 和临时 HOME 离线验证。

### Ghostty 和 tmux

Ghostty 为运行超过 30 秒的命令发送通知，需要允许 macOS 通知。tmux 新建窗格时继承 Ghostty 集成所需的环境变量。Zsh 通过 tmux 透传命令开始和结束标记，隐藏窗口也能发送。多窗格的事件共用外层终端，同时运行命令时计时可能相互影响。Catppuccin 加载后，重命名窗口的提示框使用左对齐和不透明背景。

### Yazi

文件和目录列表通过 `git.yazi` 显示 Git 状态。`sync yazi` 和 `collect yazi` 只管理 [configs/yazi](configs/yazi) 中的 `init.lua`、`yazi.toml` 和 `package.toml`。配置目录默认为 `~/.config/yazi`，也支持 `YAZI_CONFIG_HOME` 和 `XDG_CONFIG_HOME`。

新机初始化会自动安装锁定的插件。已有机器可先预览链接，确认目标文件可以替换后再同步。

```bash
./scripts/sync.sh --dry-run yazi
./scripts/sync.sh yazi
ya pkg install
./scripts/doctor.sh yazi
```

`doctor yazi` 检查配置链接、`yazi` 和 `ya` 命令以及插件入口文件。运行 `./tests/yazi-setup.sh` 可在临时 HOME 离线验证同步和检查逻辑。

## 目录结构

```text
mac-config/
├── Brewfile
├── setup.sh                    # 兼容入口
├── scripts/
│   ├── setup.sh                # 新机初始化
│   ├── runtimes.sh             # 安装最新 Node LTS、稳定版 Go / Python
│   ├── nvim.sh                 # 初始化或检查独立 AstroNvim 配置仓库
│   ├── lib.sh                  # 共享函数与工具映射
│   ├── sync.sh                 # 仓库 → 用户目录
│   ├── collect.sh              # 用户目录 → 仓库
│   ├── doctor.sh               # 只读检查
│   ├── zed-settings.sh         # Zed 配置生成入口
│   └── merge-jsonc.ts          # 基础配置与本地覆盖合并
├── tests/
│   ├── setup.sh                # Homebrew 依赖检查、安装与 Sheldon 更新失败处理
│   ├── nvim-setup.sh           # Neovim 配置部署离线回归测试
│   ├── yazi-setup.sh           # Yazi 配置和插件检查
│   └── zsh-startup.sh          # Zsh 启动和缓存检查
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
    ├── yazi/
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
./scripts/doctor.sh runtimes
./scripts/doctor.sh nvim

# 预览将从本机收集的配置
./scripts/collect.sh --dry-run

# 收集指定工具；-f 跳过覆盖确认
./scripts/collect.sh zsh tmux
./scripts/collect.sh -f zsh tmux
```

`sync` 按文件创建链接，正确的现有链接会跳过。需要替换的普通文件或其他链接会直接移除，不创建备份；移除链接不会删除其目标。若文件目标意外为真实目录，同步会报错并保留该目录。普通配置通过链接编辑后会直接反映在仓库中，可用 `git diff` 检查。

对于旧版留下的 Sheldon、Alacritty、Ghostty 等目录链接，`sync` 会先将目录内已有内容复制到本机真实目录，再移除旧链接并同步声明的文件，保留未管理的内容。原链接指向的目录保持不变。

`collect` 只收集映射表声明的配置文件，不扫描整个用户目录或应用数据目录。Zed 生成配置不能反向收集，应直接修改基础配置或本地覆盖。提交前检查差异，避免将本机路径、认证信息写进配置源文件。

`doctor` 无参数时检查完整 Brewfile、全部配置链接、运行时和 Neovim 配置仓库；指定工具时只检查所选配置及相关检查项。`runtimes` 和 `nvim` 是 doctor 专用检查项，不适用于 `sync` 或 `collect`。前者检查默认运行时的命令路径、版本及 Python 的 pip、venv 支持；后者检查 Neovim 命令、`init.lua` 配置入口、仓库根目录和来源，不启动 Neovim 或安装插件。检查不联网查询最新发布版本，不会自动安装或修复；发现缺失或错误时返回非零状态。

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
