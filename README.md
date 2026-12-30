<div align="center">

# Ming-Store

**面向中国大陆用户的 GitHub 项目浏览器**

浏览 · 发现 · 翻译 · 加速下载 · 本地管理

Flutter · go_router · Riverpod · FlClash 风格液态玻璃 UI

[![CI](https://github.com/Ming-QWQ520/Ming-Store/actions/workflows/ci.yml/badge.svg)](https://github.com/Ming-QWQ520/Ming-Store/actions/workflows/ci.yml)
[![Release](https://github.com/Ming-QWQ520/Ming-Store/actions/workflows/release.yml/badge.svg)](https://github.com/Ming-QWQ520/Ming-Store/actions/workflows/release.yml)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)

</div>

## 1. 项目简介与定位

Ming-Store 是一款偏向中国大陆用户的 GitHub 项目浏览器。交互体验接近“逛贴吧 / 刷抖音”：高信息密度、强即时反馈、单手可操作、无限滚动浏览。

它解决的问题：

- GitHub 在中国大陆访问不稳定：下载与图片资源默认经 [gh-proxy.com](https://gh-proxy.com) 加速。
- 项目描述与 README 多为英文：内置 LLM 翻译（默认 DeepSeek），一键切换原文 / 译文，Markdown 结构原样保留。
- Release 下载繁琐：后台下载 + 通知栏进度 + SHA-256 校验 + 一键安装 APK 的完整闭环。
- 已下载文件难管理：Library 按项目聚合本地文件，检测更新、删除、重新下载一站完成。

当前仅支持 **Android**。

## 2. 功能特性

| 模块 | 能力 |
| --- | --- |
| 发现 | 近期热门 / 最近更新 / 最近创建三种排序，语言筛选，无限滚动，下拉刷新，收藏 |
| 搜索 | 输入防抖，支持语言、Star 范围、更新时间筛选 |
| 项目详情 | 仓库主（头像 / 用户名 / User 或 Organization 标识）、仓库名称（复制全名与 URL）、简介（译文 / 原文切换）、Topics 标签、Issue（数量 / 列表 / 详情 / 评论）、Pull Request（数量 / 列表 / 详情 / 变更文件）、Actions（运行列表 / Jobs 概要）、贡献者（头像 / 用户名 / 贡献数）、关注者与 Star 数、默认分支与分支切换、代码树与文件查看（语法高亮）、提交列表与提交 diff 概要 |
| README 翻译 | 译文默认覆盖原文显示，可随时切回原文；链接、图片、代码块、表格、徽章原样保留；翻译结果本地缓存，切换不重复请求；翻译损坏结构时自动回退原文 |
| LLM 供应商 | 默认内置 DeepSeek（`deepseek-chat`），可在设置中添加任意 OpenAI-compatible 供应商（自定义 Base URL / API Key / 模型 / 请求头 / 响应路径） |
| 加速下载 | 所有 GitHub 资源统一构造 `https://gh-proxy.com/<原始 URL>`，支持断点续传，可在设置中关闭 |
| 后台下载 | Android 前台服务保活；通知栏显示文件名、进度、速度、总进度；支持暂停全部 / 继续全部；点击通知进入下载管理页 |
| 灵动岛 | App 内顶部胶囊进度提示（进度 / 速度 / 任务数），与通知栏独立，可在设置中关闭 |
| 更新流程 | 检测 → 用户确认 → 下载 → SHA-256 校验 → 提示安装；校验失败不会继续安装 |
| Library | 按项目聚合已下载文件，显示本地版本与最新版本对比，支持更新、删除、重新下载、安装 APK |
| UI | 完全仿照 FlClash：悬浮液态玻璃底部导航栏、分组卡片设置页、三档液态玻璃（无 / 标准 / 极致） |

## 3. 截图

> 截图将在首个 Release 发布后补充。可先在 [Actions](https://github.com/Ming-QWQ520/Ming-Store/actions) 页面下载调试 APK 体验。

| 首页 | 详情 | 下载 |
| --- | --- | --- |
| _待补充_ | _待补充_ | _待补充_ |

## 4. 技术栈与架构

- **框架**：Flutter 3.50.1（stable）/ Dart 3.x，仅 Android。
- **架构**：Clean Architecture + MVVM。Domain 层为纯 Dart（Entity / Repository 接口）；Data 层负责 GitHub API、gh-proxy URL、SQLite、LLM 翻译、哈希校验；Presentation 层由 Riverpod 驱动。
- **路由**：`go_router`，底部导航使用 `StatefulShellRoute.indexedStack` 保持各 Tab 的栈与滚动位置；详情、Issue、PR、Actions、代码、提交、供应商管理等均为子路由，支持深链与返回。
- **状态管理**：`flutter_riverpod` + `riverpod_annotation`（`@riverpod` 代码生成，`build_runner` 在 CI 中运行），依赖注入统一通过 `ProviderScope` 完成。
- **UI**：不限定设计体系；视觉、悬浮导航栏、设置样式与液态玻璃效果以 [FlClash](https://github.com/concord-net/FlClash) 为硬性参照，底层采用 FlClash 同款组件库 [prism_ui](https://pub.dev/packages/prism_ui)（`NavigationDock` / `LiquidGlassHost` / `LiquidGlassScope`）。
- **存储**：sqflite（下载记录、翻译缓存、供应商配置、收藏、浏览历史）+ shared_preferences（设置）。
- **下载**：background_downloader（前台服务 / 每任务通知栏进度 / 断点续传）+ flutter_local_notifications（汇总通知：“已完成 X / 总计 Y”与“暂停全部 / 继续全部”动作）+ crypto（SHA-256）。
- **Markdown**：flutter_markdown + re_highlight（代码高亮），图片同样经 gh-proxy 加速。

```
lib/
├── main.dart
├── app/            # 路由、主题、液态玻璃档位、悬浮导航栏外壳、灵动岛
├── core/
│   ├── network/    # GitHub API、gh-proxy URL 构造、统一异常映射
│   ├── database/   # sqflite 表与 DAO
│   ├── download/   # 下载管理、哈希校验、更新流程编排
│   ├── translation/# LLM 供应商抽象、DeepSeek、Markdown 结构保护、缓存
│   └── providers/  # 全局 Provider（数据库、网络、设置）
├── features/       # feed / search / detail / downloads / library / settings
└── shared/         # 公共组件、工具函数
```

## 5. 安装与构建

**所有构建均通过 GitHub Actions 完成，仓库不提供本地构建指引。**

1. 打开 [Actions → Release](https://github.com/Ming-QWQ520/Ming-Store/actions/workflows/release.yml)，点击 **Run workflow**（可选填写 tag、勾选“创建 GitHub Release”）。
2. 等待工作流完成，在 Summary 页面的 Artifacts 中下载 `ming-store-release-apk`。
3. 将 APK 传输到手机安装（需允许安装未知来源应用）。

每次推送代码时，`CI` 工作流会自动执行：依赖安装 → `build_runner` 代码生成 → `flutter analyze`（零 error / 零 warning）→ `flutter test` → 调试 APK 编译验证。

## 6. 使用指南

### 6.1 配置翻译供应商

1. 进入 **设置 → 翻译 → 翻译供应商**。
2. 内置的 **DeepSeek** 默认已存在，点击进入填写 API Key（Base URL 与模型已预置为 `https://api.deepseek.com/chat/completions` / `deepseek-chat`）。
3. 保存后返回，设为“当前使用”。项目描述与 README 将自动翻译为中文并缓存。

### 6.2 添加其他供应商

在“翻译供应商”页点击“添加供应商”，填写名称、Base URL（需为 OpenAI-compatible 的 `/chat/completions` 接口）、API Key、模型名，可选填写额外请求头（每行 `Key: Value`）与响应路径（默认 `choices[0].message.content`，支持 `a.b[0].c` 形式）。

### 6.3 gh-proxy 加速

**设置 → 网络 → 使用 gh-proxy 加速**，默认开启。开启后所有 GitHub 下载、头像、图片与原始文件请求均通过 gh-proxy.com 中转；关闭后直连 GitHub。

### 6.4 液态玻璃档位

**设置 → 外观 → 液态玻璃**：

- **无**：关闭玻璃效果，导航栏为普通实色悬浮栏。
- **标准**：整层雾面玻璃，无色散。
- **极致**：雾面与清晰底图混合，边缘色散 / 折射增强。

### 6.5 灵动岛

**设置 → 下载 → 灵动岛**，默认开启。下载进行中 App 顶部显示胶囊进度提示，点击可进入下载管理页；App 切到后台后由通知栏接管。

### 6.6 README 原文 / 译文切换

项目详情页 README 区域提供“原文 / 译文”切换按钮，默认按“设置 → 翻译 → README 默认显示译文”决定。译文按原文哈希、语言与供应商缓存，切换不会重复请求翻译。

### 6.7 详情页模块

顶部可折叠区域展示仓库主、仓库名称、简介、标签、统计信息与分支切换；下方 Tab 依次为 README、代码、提交、议题、拉取请求、操作、贡献者、关注者。各模块均支持分页、错误重试与速率限制提示。

### 6.8 下载与更新流程

1. 在详情页点击“下载”，选择 Release 资产，开始后台下载。
2. 下载完成后自动计算 SHA-256 并与 Release 提供的校验文件（如 `checksums.txt`、`SHA256SUMS`）比对。
3. 校验通过后提示安装（APK）；非 APK 文件提示“文件已就绪”并保留在 Library。
4. 校验失败会提示并提供“重新下载 / 放弃”，不会继续安装。
5. Library 中可对已下载项目“检查更新”，有新版本时点击“更新”重复上述流程。

## 7. gh-proxy 加速说明

Ming-Store 使用 [gh-proxy.com](https://gh-proxy.com) 作为唯一默认加速通道，格式为：

```
https://gh-proxy.com/https://github.com/owner/repo/releases/download/v1.0.0/app.apk
```

详情见 gh-proxy 官方文档：<https://gh-proxy.com/docs/github-accelerator>。

## 8. CI 说明

| 工作流 | 触发方式 | 内容 |
| --- | --- | --- |
| `ci.yml` | push / pull_request 自动触发 | `flutter pub get` → `dart run build_runner build` → `flutter analyze --no-fatal-infos` → `flutter test` → `flutter build apk --debug`（编译验证仅发生在 CI） |
| `release.yml` | `workflow_dispatch` 手动触发 | 构建 Release APK → 上传 artifact → 可选创建 GitHub Release 并附加 APK |

## 9. 开源协议

本项目基于 [GNU General Public License v3.0](LICENSE) 开源。你可以自由使用、修改与分发，但分发时必须同样以 GPL-3.0 授权并保留版权声明。

## 10. 致谢

- [komi-store](https://github.com/komi-store/komi-store) —— 产品思路参考（发现、浏览、下载、管理）。
- [FlClash](https://github.com/concord-net/FlClash) 与 [prism_ui](https://github.com/chen08209/prism_ui) —— UI 设计、悬浮底部导航栏、设置样式与液态玻璃效果的参照。
- [gh-proxy.com](https://gh-proxy.com) —— GitHub 资源加速服务。
