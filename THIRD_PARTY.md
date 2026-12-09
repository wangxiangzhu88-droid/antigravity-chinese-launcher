# 组件来源与许可

| 组件 | 来源和用途 | 分发情况 |
| --- | --- | --- |
| 启动脚本、适配层、包选择器和构建脚本 | 本项目编写，提供 Dock 单图标启动和版本选择 | 仓库提供源码 |
| 「引语」图标 | 本项目使用图像生成工具创作，经选稿、裁切后用于构建 | 仓库提供独立 PNG 图像 |
| Antigravity-Chinese-Localization | aabbWei 和社区贡献者维护。启动器运行时调用其签名校验、通信和窗口监视函数，使用其中文词库 | 用户单独从上游取得；仓库附完整上游许可证 |
| Google Antigravity | Google 的客户端、产品名称及原图标 | 用户自行安装官方客户端；选用原图标时仅从本机原版读取。源码包不分发该图标 |
| Node.js 与 macOS 工具 | 使用用户本机的运行环境和系统工具 | 图形安装器按架构从 nodejs.org 获取 Node.js v24.23.0，校验 SHA-256 并保留该发布包 LICENSE。macOS 工具由系统提供 |

## 上游项目

Copyright (c) 2026 aabbWei  
Copyright (c) 2026 antigravity-cn-community contributors

上游采用 MIT 许可证。复制或再分发上游软件的副本或实质性部分时，须保留其版权与许可声明。仓库中的许可证原文取自本次对照的 2.39.0 版本。[上游版本](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization/tree/v2.39.0) · [随附的 MIT 许可证全文](licenses/upstream-MIT.txt)

## 本项目与第三方权利

本项目是非官方启动辅助工具，与 Google 无隶属或赞助关系。安装时若选择原图标，构建脚本将本机原版图标复制进本机生成的启动器，仅供本机显示。Google 图标权利归其权利人所有，项目的 MIT 许可不涵盖它。分享时请分发源码。

本项目自有源码和「引语」图标采用 [MIT 许可证](LICENSE)。上游 MIT 的适用范围是上游作品。Google 产品及商标归各自权利人所有。使用 Google 客户端应遵循适用的产品条款。[Google Antigravity 服务条款](https://antigravity.google/terms/)

图形安装器运行时从该 Node.js 官方发布目录获取本机架构的压缩包，使用构建时固定的 SHA-256 校验。许可证随实际下载的运行时保存。[Node.js v24.23.0 校验清单](https://nodejs.org/dist/v24.23.0/SHASUMS256.txt)
