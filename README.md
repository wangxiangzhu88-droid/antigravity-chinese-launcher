<img src="art/icon.png" width="96" height="96" alt="Antigravity 中文启动，米白底、钴蓝色折带引号的「引语」图标">

# Antigravity 中文启动

从 macOS Dock 一键打开 Google Antigravity 的社区中文界面。启动后由主程序接管同一个 Dock 图标，可以直接从图标菜单退出，使用期间无需保持终端打开。

本项目提供 macOS 启动器和汉化包版本选择逻辑。中文词库、窗口翻译、Google 签名检查及保留签名的中文启动方案来自 **Antigravity-Chinese-Localization**。本项目是独立社区工具，与 Google 无隶属或赞助关系。[上游项目](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization)

## 第一次安装

下载 **Antigravity 中文启动安装器.dmg**，双击打开，再双击里面的安装器。选择「引语」或「本机原图标」，安装器会检测 Google 原版、自动下载适配的汉化包和所需运行环境。完成后点「打开中文版」。

[图形安装教程](INSTALL.md) · [开发者源码构建](BUILD.md)

## 日常使用

点「Antigravity 中文启动」打开中文版。再次点图标可切回窗口，右键选「退出」可关闭主程序。直接从 Finder 打开 Google 原版时，会走原版启动流程。

启动器每次启动时读取客户端版本。已安装的汉化包匹配时直接使用；版本变化时从上游 GitHub Releases 查找对应的稳定版 `default.zip`，验证 SHA-256 和包内声明的客户端版本，成功后切换缓存。未找到匹配包、离线或校验失败时继续尝试上一份。旧词库可能遗漏新文案。图形安装的缓存位于 `~/Library/Application Support/HanDock/managed`。

启动器只读取 Google 客户端并运行其原始可执行文件。官方更新仍由客户端管理。2.39.0 的本机方案已验证单图标、中文窗口和正常退出。未来客户端或上游内部接口变化时可能需要适配。macOS 系统菜单及托盘的翻译范围以上游签名启动模式为准。

## 源码与卸载

开发者可在装有 Xcode 命令行工具的 Mac 上执行 `installer/build-dmg.command` 重建磁盘映像。默认产物位于 `dist/`。图形安装器与其更新助手支持 arm64 和 x86_64，可执行文件采用本地签名。

`src/HanDock` 负责 Dock 启动与主程序接管；`src/session.cjs` 在本机加载用户安装的上游模块；`src/select-package.py` 负责版本选择、校验和回退。「引语」图标的构建原图位于 `art/icon.png`。

卸载时先退出启动器，将其移出 Dock，并将自己构建的「Antigravity 中文启动.app」移入废纸篓。要清理单独安装的社区包与缓存，再移除个人资源库中的 `Application Support/HanDock`。

## 致谢与许可

上游作者为 **aabbWei** 和 **antigravity-cn-community contributors**。上游采用 MIT 许可证。仓库附有其完整版权声明、授权条件与免责声明。本项目的 Dock 接管、包选择脚本及「引语」图标在本项目中制作。完整的组件归属与本项目的 MIT 许可见说明。[第三方声明](THIRD_PARTY.md) · [上游 MIT 许可原文](licenses/upstream-MIT.txt)
