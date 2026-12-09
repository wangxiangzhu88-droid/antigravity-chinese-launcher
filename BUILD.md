# 从源码构建「Antigravity 中文启动」（macOS）

安装完成后，点 Dock 里的「Antigravity 中文启动」（显示你在安装时选择的图标）就能打开中文界面。从同一图标右键选「退出」，可以关闭主程序。首次安装要用一次终端，之后无需保持终端打开。

## 1. 准备 Google 客户端和本机构建工具

从 Google 下载 **Antigravity 桌面应用**，放进 Finder 左侧的「应用程序」，先按 Google 的正常流程打开并完成首次设置。保存当前工作，按 ⌘Q 退出。[Google Antigravity](https://antigravity.google/)

从 Node.js 官网安装当前 LTS 版本。安装后重新打开「终端」，逐行执行下面三个命令。第一行会打印客户端版本，例如 `2.39.0`，下一步要用这个数字。[Node.js 下载](https://nodejs.org/en/download)

```sh
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' /Applications/Antigravity.app/Contents/Info.plist
node --version
/usr/bin/python3 --version
```

Node.js 需 18.18 或更高版本，Python 需 3.9 或更高版本。如果 macOS 提示安装开发者命令行工具，按系统提示安装；也可执行 `xcode-select --install`。完成后再运行第三行确认。

## 2. 下载两个 ZIP

| 下载什么 | 从哪里获取 | 用来做什么 |
| --- | --- | --- |
| 启动器源码 ZIP | 在本 GitHub 仓库首页点绿色 **Code → Download ZIP** | 构建 Dock 启动器。解压后能看到 `build.command`、`src` 和 `art` |
| 社区汉化包 `default.zip` | 在[上游 Releases](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization/releases) 打开明确支持你客户端版本的发布，在 **Assets** 下载 `default.zip` | 提供中文词库和翻译模块。请按资产文件名选择，避开同页的 Source code ZIP 和单独的 ASAR 文件 |

客户端为 2.39.0 时可以直接打开[对应发布页](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization/releases/tag/v2.39.0)。首次安装若找不到适配版本，先等上游发布；以后客户端更新时，启动器才有已经安装的词库可回退。

检查汉化包时，在终端输入 `shasum -a 256 `（末尾留一个空格），把下载的 `default.zip` 拖进去，按回车。将输出的 64 位值与同一发布中 `default.zip` 的 SHA-256 对照。若浏览器下载后自动解压，可先关闭浏览器的自动解压选项再下载一次。

## 3. 放好社区汉化包

1. 双击 `default.zip` 解压，打开解压目录，找到**同时含有 `localize.js` 文件和 `src` 文件夹**的那一层。
2. 在终端执行 `mkdir -p "$HOME/Library/Application Support/HanDock/base"`。打开 Finder，按 ⇧⌘G，粘贴 `~/Library/Application Support/HanDock/base` 并回车。
3. 把第 1 步那一层的**全部内容**复制进 `base`。只需复制，不用执行里面的补丁安装程序。
4. 回终端执行下面这行。看到「汉化包位置正确」再继续。如果没显示，通常是多套了一层 `default` 文件夹。

```sh
test -f "$HOME/Library/Application Support/HanDock/base/localize.js" && test -f "$HOME/Library/Application Support/HanDock/base/src/macos-launch.js" && echo '汉化包位置正确'
```

## 4. 构建、安装并放进 Dock

1. 解压**启动器源码 ZIP**。在终端输入 `cd `（末尾留空格），把含 `build.command` 的源码文件夹从 Finder 拖到终端，回车。
2. 执行下面两行。先运行第一行，看到图标选择提示后输入选项并回车。构建成功后再运行第二行，在 Finder 中选中成品。

```sh
/bin/zsh ./build.command
open -R "./build/Antigravity 中文启动.app"
```

   - **1 / 直接回车 — 引语**。使用项目自带的米白底、蓝色引号。
   - **2 — 本机反重力原图标**。从这台 Mac 的 `/Applications/Antigravity.app` 读取原图标，放入本机生成的「Antigravity 中文启动.app」。原图标不随源码提供；此成品仅供本机使用。如要分享，请分享源码，让对方在自己的 Mac 上选择。
   - 想换图标时，先退出启动器，移走源码 `build` 中的旧成品，再运行构建并重新选择。若提示找不到原图标，可检查 Google 原版安装位置，或重新运行选 1。

3. 在终端执行 `mkdir -p "$HOME/Applications"`。回到 Finder，按 ⇧⌘G，输入 `~/Applications`。把刚构建的「Antigravity 中文启动.app」移到这里，再将它拖到 Dock 的应用区域。现在可以关掉终端。
4. 如果 Dock 已固定 Google 原版，右键其图标，在「选项」里取消「在程序坞中保留」。磁盘上 `/Applications/Antigravity.app` 要保留，启动器每次启动都会用到它。

## 5. 自己验证一次

- **打开**：先把正在运行的 Antigravity 正常退出，再点 Dock 中名为「Antigravity 中文启动」的图标（悬停可查看名称）。等主窗口加载，确认侧栏出现「新建对话」「自动化」「插件」等中文文字。
- **看图标**：与反重力会话对应的运行图标应只有一个。若还看到原版图标，确认它是否只是另一个固定项。
- **退出**：右键 Dock 里的「Antigravity 中文启动」→「退出」。窗口应关闭；如果系统开启了运行指示点，图标下的小点也会消失。已固定的图标会留下，下次可以直接点开。

## 遇到问题

| 现象 | 怎么处理 |
| --- | --- |
| 提示找不到 Google 原版 | 在 Finder 的「应用程序」检查 `Antigravity.app` 所在位置，重新执行第 1 步的版本命令 |
| 终端能运行 Node，Dock 却提示找不到 | 在同一终端先运行 `node --version`，再按第 4 步重新构建。构建会记下当时使用的 Node 路径 |
| 构建提示已有旧版 | 先把源码目录 `build` 中原有的「Antigravity 中文启动.app」移走，再构建 |
| macOS 显示安全提示 | 先核对源码和下载来源。用本机源码构建；如需手动允许，请按系统的「隐私与安全性」提示操作。[Apple 的应用安全说明](https://support.apple.com/zh-cn/102445) |
| 更新后少数文字仍为英文 | 再次从「Antigravity 中文启动」启动以检查对应汉化包。未发布匹配包时会尝试已有词库；系统菜单和托盘的翻译范围以上游说明为准 |

卸载时，退出启动器，把 Dock 图标和个人「应用程序」里的「Antigravity 中文启动.app」移走。若要一并移除汉化包及其缓存，再将 `~/Library/Application Support/HanDock` 移入废纸篓。
