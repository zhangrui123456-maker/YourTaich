<p align="center">
  <img src="docs/icon/icon-256.png" width="112" alt="YourTaich 图标 / icon" />
</p>

<h1 align="center">YourTaich</h1>

<p align="center"><b>把 LearnHarness 装进口袋 · LearnHarness in your pocket</b></p>

<p align="center">
  <a href="https://github.com/zhangrui123456-maker/YourTaich/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/zhangrui123456-maker/YourTaich?display_name=tag&label=release" /></a>
  <a href="LICENSE"><img alt="License: AGPL-3.0-only" src="https://img.shields.io/badge/license-AGPL--3.0--only-blue" /></a>
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android%208.0%2B%20arm64-3ddc84" />
</p>

<p align="center"><a href="#中文">中文</a> · <a href="#english">English</a></p>

---

## 中文

YourTaich 是 [LearnHarness](https://github.com/amosblomqvist/learnharness) 的手机端复刻：完整的教学 Agent、练习系统、知识图谱与社区插件运行时，全部跑在你的手机上；界面按 [dsh-Go](https://github.com/ccch1mneyyy/dsh-Go) 的手机交互重新设计，也可以连接电脑上的服务。

<p align="center"><em>Measure → Plan → Teach → Practice → Remember.</em></p>

### 截图

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="240" alt="首页" /><br /><sub>首页 · 教学/练习分流</sub></td>
    <td align="center"><img src="docs/screenshots/drawer.png" width="240" alt="会话抽屉" /><br /><sub>会话抽屉 · 搜索与筛选</sub></td>
    <td align="center"><img src="docs/screenshots/settings.png" width="240" alt="设置" /><br /><sub>设置 · 运行环境与插件</sub></td>
    <td align="center"><img src="docs/screenshots/appearance.png" width="240" alt="外观" /><br /><sub>外观 · 主题与配色</sub></td>
  </tr>
</table>

### 下载与安装

从 [Releases](https://github.com/zhangrui123456-maker/YourTaich/releases/latest) 下载 `YourTaich-0.1.2-arm64-v8a.apk`：

1. 在 Android 手机上允许“安装未知应用”，打开 APK 安装。
2. 首次启动会解压内置的 Ubuntu 24.04 + Node.js 运行时，约 1–3 分钟（约 1.1 GB 磁盘）。
3. 按引导选择语言与 Providers（自带 API Key、ChatGPT/Copilot/Grok 订阅或 OpenAI 兼容端点）后即可开始教学。

要求：Android 8.0（API 26）及以上、arm64-v8a。应用为侧载分发（targetSdk 28，便于 PRoot 在应用私有目录执行），不面向 Google Play。

### 这是什么

LearnHarness 是一个“为学习而生的 Agent Harness”：它先测量你当前理解到哪里，规划一条通往目标的依赖路径，一步一步地教学（预测 → 解释 → 检查理解 → 修复混淆），再通过独立练习让知识变得可用；所有学到的命题与推理链沉淀为跨会话的知识图谱。

YourTaich 没有用原生代码重写这套教学逻辑，而是：

1. **保留 LearnHarness 的完整 Web 运行时**（Next.js 服务端 + 浏览器 UI + 插件宿主），因此教学、练习、图谱、提示词覆盖、成本统计、社区插件等行为与上游一致。
2. **加一层 dsh-Go 风格的手机外壳**（Flutter）：首次引导、运行时安装进度、外观/语言、运行环境管理、远程主机切换、悬浮操作柄、全屏 WebView。
3. **在 Android 上内置 PRoot Ubuntu 运行时**：Ubuntu 24.04 + Node.js 24 + YourTaich 服务端，数据保存在应用私有目录，无需 Root、无需 Termux。
4. **按 dsh-Go 的视觉语言重做 Web UI**：不是给原界面套壳，而是从主题 token、顶栏、侧栏、会话流、输入舱、设置面板到对话框逐项重绘——薰衣草灰底、白色圆角卡片、单一蓝色强调色、底部弹出式面板、右对齐气泡、悬浮输入胶囊；同时补齐手机交互（抽屉侧栏、16px 输入防缩放、安全区、触控目标、底部导航）。
5. **内置中文界面插件**：简体中文汉化、中文字体与排版适配随运行时分发（可在设置中关闭），让中文用户在手机上即开即用。

> YourTaich 是 LearnHarness 的衍生作品，不是官方发行版，也未获得上游作者背书。两者均以 **AGPL-3.0-only** 发布。

### 功能

| 能力 | 状态 |
| --- | --- |
| 教学会话：探查起点、Mermaid 计划、逐步讲解与提问 | ✅ 完整运行时 |
| 练习会话：提交思路、揭示解答、下一题 | ✅ |
| 思考框、置信度、旁问（side questions）、引用 | ✅ |
| 知识图谱：自动抽取、推理链、来源/文件夹、图谱工具 | ✅ |
| 笔记导入（Markdown/TXT/PDF，无 OCR） | ✅ |
| 模型：BYOK API Key、ChatGPT/Copilot/Grok 订阅连接、Claude Code CLI、OpenAI 兼容端点 | ✅（订阅登录走 Web 流程） |
| Web 搜索：Tavily / Brave / Exa / Firecrawl / Ollama | ✅ |
| 听写（Deepgram） | ⚠️ 需要 WebView 麦克风授权（见限制） |
| 核心插件：Flashcards、Coding Questions、Drawing Pad、Rich Code Blocks | ✅ 随运行时打包，默认关闭 |
| 社区插件（API v1，`plugins/<id>/{dist,data}`） | ✅ 宿主未改动，官方/社区包直接兼容 |
| 主题、提示词覆盖、上下文压缩、成本表 | ✅ |
| dsh-Go 风格界面：浅色 / 深色预设、圆角卡片、底部面板、手机输入舱 | ✅ |
| 简体中文界面插件（汉化、中文字体、排版适配、中英切换） | ✅ 随运行时打包，默认启用 |
| 手机文件 / 工作区带入（回形针或悬浮柄；复制到 `/root/imports`、`/root/workspace`） | ✅ 本机模式 |
| 后台研究 / PDF 阅读 / 视觉标注 | ✅（纯服务端能力） |
| 交互式 Demo（需要 Chromium） | ⚠️ 运行时未内置浏览器，会优雅降级 |
| 电脑连接（同一 Wi-Fi，HTTP） | ✅ |
| 电脑连接（SSH 隧道） | 🚧 路线图 |
| iOS 本机运行时 | 🚧 路线图（iOS 可用远程模式） |

完整的逐项说明见 [docs/FEATURES.md](docs/FEATURES.md)。

### 界面

界面是这次复刻的重点：保留 LearnHarness 的 DOM、测试钩子与插件挂载点，在其上实现一套 dsh-Go 风格的皮肤与手机布局。

- **设计 token**：12 个主题色由 `src/core/themes.ts` 生成 CSS 变量；默认浅色 “DSH Go”（`#f3f4fb` 底、白色卡片、`#4b67b4` 单一强调色），另附深色 “DSH Go Night”。所有原有主题仍然可用。
- **皮肤层** `app/dsh-skin.css`：顶栏悬浮胶囊、圆形图标按钮、侧栏分组卡片、会话气泡与工具卡、底部输入舱、统计行、设置分组卡片与 46×28 开关、底部弹出式对话框与把手、图谱/链表面板、插件设置页——全部按手机宽度（390px 起）重新排布。
- **原生外壳同步**：Flutter 的启动/引导/运行环境页面使用同一套色板与圆角，WebView 背景与状态栏颜色跟随明暗主题，避免加载时闪白。悬浮运行柄可拖动，松手后贴边收起为小圆标，点一下展开、再点打开菜单，不再压住页面底部按键。
- **中文排版**：内置 `zh-cn-ui` 插件提供汉化、中文字体与标点/断行适配；首次启动自动启用，用户可在 Settings → Community plugins 关闭。

### 架构

```text
┌────────────────────── Android App (Flutter) ──────────────────────┐
│ Onboarding · Settings hub · Runtime page · Remote page · WebView  │
│        │ MethodChannel / EventChannel        │ http://127.0.0.1  │
│        ▼                                     ▼                    │
│ Kotlin RuntimeManager                        WebView (LearnHarness│
│  ├─ RuntimeInstaller (assets → rootfs)        UI + plugins)       │
│  ├─ RuntimeLauncher (PRoot + Node)                                │
│  └─ RuntimeService (foreground keep-alive)                        │
└──────────────────────────────┬────────────────────────────────────┘
                               │ PRoot (ptrace user-space)
┌──────────────────────────────▼────────────────────────────────────┐
│ Ubuntu 24.04 rootfs (app-private files/runtime/rootfs)            │
│  /opt/node/bin/node                                               │
│  /opt/yourtaich/app/server.js   ← Next.js standalone              │
│  /root/.yourtaich/data          ← chats, graph, settings, plugins    │
│  /root/imports                  ← phone files brought in          │
└───────────────────────────────────────────────────────────────────┘
```

详细设计、端口、启动参数与故障恢复见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

### 仓库结构

```text
YourTaich/
├─ server/                 LearnHarness 源码分支（品牌化 + 手机适配）
│  ├─ app/ components/ src/ ...       上游 Next.js 应用
│  ├─ plugins/                        官方插件源码（4 个核心 + 示例）
│  └─ core-plugins.json               随包核心插件选择
├─ app/                    Flutter 手机外壳
│  ├─ lib/                 Dart：引导、主页、设置、运行时状态
│  └─ android/             Kotlin：PRoot 安装/启动/前台服务
├─ scripts/build-runtime.py  组装 arm64 Ubuntu+Node+服务端+PRoot
├─ builtin-plugins/           随运行时分发的内置插件（zh-cn-ui）
├─ runtime/                运行时构建缓存/工作目录（gitignore）
├─ docs/                   架构、功能、插件、构建文档与发布素材
└─ build/                  本地构建日志与冒烟截图（gitignore）
```

### 从源码构建

#### 1. 在电脑上跑完整的 YourTaich 服务

```powershell
cd server
npm ci
npm run plugins:setup
npm run build
$env:PORT="3000"; $env:HOSTNAME="127.0.0.1"; node .next/standalone/server.js
```

打开 `http://127.0.0.1:3000`，在 Settings → Providers 里配置模型后即可开始教学。

#### 2. 构建 Android APK（含本机运行时）

前置：Flutter 3.50+、JDK 21、Android SDK 36、Python 3.10+。

```powershell
# 组装 arm64 运行时（下载 Ubuntu/Node/PRoot 并压缩，约 5-15 分钟）
python -I scripts/build-runtime.py

# 构建 APK
cd app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

产物：`app/build/app/outputs/flutter-apk/app-release.apk`（约 104 MB，含 r4 运行时）。

> 若仓库路径含中文，release 构建会失败或产出缺少图标字体的 APK；请把 `app/` 复制到纯英文真实目录（`subst`/junction 不够）再构建。详见 [docs/BUILD.md](docs/BUILD.md)。

> 运行时包约 100–200 MB，APK 会相应变大。首次启动在手机上解压约需 1–3 分钟。

#### 3. 连接模式（不上本机运行时）

在电脑上以 `HOSTNAME=0.0.0.0` 启动服务，手机与电脑连同一 Wi-Fi，在 YourTaich 里选择“连接我的电脑”，填写 `http://<电脑IP>:3000`。

### 插件兼容

- **宿主未改动**：`src/server/plugins.ts`、`plugin-host.ts`、`scripts/plugin-loader.cjs`、`public/plugin-loader.js` 与上游一致。
- **核心插件**：随运行时在 `core-plugins/<id>/` 提供，可在 Settings → Core plugins 启用。
- **内置中文插件**：`zh-cn-ui` 原样打包在 `/opt/yourtaich/builtin-plugins/zh-cn-ui`，运行时首次启动复制到数据目录并默认启用；用户关闭后不会被重新打开。
- **社区插件**：放在运行时数据目录 `plugins/<id>/dist/`（手机上是 `/root/.yourtaich/data/plugins/<id>/`），Settings → Community plugins 刷新并显式启用（先退出 Restricted mode）。
- 插件作者可使用上游的 authoring skill 与 API v1 类型，无需为 YourTaich 做任何修改。

详见 [docs/PLUGINS.md](docs/PLUGINS.md)。

### 已知限制

- **真机验证范围**：已在 arm64 Android 真机上通过 ADB 安装并验证启动、运行时解压、中文界面、设置页与文件/文件夹导入选择器；完整的教学会话（需要模型供应商 Key）未在真机上逐项验收。
- **Electron 专属能力**：订阅登录的原生浏览器桥、自动更新、窗口控制不存在于 WebView；订阅仍可通过 Web 流程使用，更新由 APK 负责。
- **文件附件**：网页回形针在手机上会打开原生选择器；选文件复制到 `/root/imports`，选文件夹则经 SAF 只读取用户选中的目录并复制到 `/root/workspace`，作为受限工作区。复制是单向的：运行时内的改动不会写回手机原目录。
- **Demo 执行**：上游用 Electron 内置浏览器执行交互演示；手机运行时没有 Chromium，相关工具会失败或降级，其余功能不受影响。
- **targetSdk 28**：为了让 PRoot 能执行应用私有目录中的二进制（与 Termux/dsh-Go 相同的选择）。这适合侧载/F-Droid 分发，不适合 Google Play。
- **听写**：WebView 需要麦克风权限；当前版本未接入运行时权限请求，可通过设置页确认浏览器权限后再使用。

### 许可与对应源码

- YourTaich 与 LearnHarness：**AGPL-3.0-only**。完整许可证见 [LICENSE](LICENSE)。
- 上游：<https://github.com/amosblomqvist/learnharness>
- 本仓库即对应源码（Corresponding Source）。分发 APK 时请同时提供本仓库地址或书面要约。
- PRoot（GPL-2.0）、Ubuntu 基础系统、Node.js、Flutter 及 npm 依赖的通知见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- 内置 `zh-cn-ui` 插件由 tamako 编写，原样打包；上游未附许可证文件，再分发授权请联系原作者。

YourTaich 与 LearnHarness 的名称与标识归各自所有者；本项目不代表上游官方。

---

## English

YourTaich is a mobile port of [LearnHarness](https://github.com/amosblomqvist/learnharness): the complete teaching agent, practice system, knowledge graph and community plugin runtime, running entirely on your phone. The interface is redesigned around the mobile interaction language of [dsh-Go](https://github.com/ccch1mneyyy/dsh-Go), and it can also connect to a server on your computer.

<p align="center"><em>Measure → Plan → Teach → Practice → Remember.</em></p>

### Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="240" alt="Home" /><br /><sub>Home · teach / practice</sub></td>
    <td align="center"><img src="docs/screenshots/drawer.png" width="240" alt="Sessions drawer" /><br /><sub>Sessions · search and filter</sub></td>
    <td align="center"><img src="docs/screenshots/settings.png" width="240" alt="Settings" /><br /><sub>Settings · runtime and plugins</sub></td>
    <td align="center"><img src="docs/screenshots/appearance.png" width="240" alt="Appearance" /><br /><sub>Appearance · themes and colors</sub></td>
  </tr>
</table>

### Download and install

Download `YourTaich-0.1.2-arm64-v8a.apk` from [Releases](https://github.com/zhangrui123456-maker/YourTaich/releases/latest):

1. Allow "install unknown apps" on your Android phone, then open the APK.
2. On first launch the bundled Ubuntu 24.04 + Node.js runtime is extracted (about 1–3 minutes, ~1.1 GB of storage).
3. Follow the onboarding: choose a language and a provider (BYOK API key, ChatGPT/Copilot/Grok subscription, or any OpenAI-compatible endpoint), and start learning.

Requirements: Android 8.0 (API 26) or newer, arm64-v8a. The app is distributed for sideloading (targetSdk 28 so PRoot can execute binaries from the app's private directory); it is not intended for Google Play.

### What it is

LearnHarness is "an agent harness built for learning": it measures where your understanding actually is, plans a dependency path toward your goal, teaches step by step (predict → explain → check understanding → repair confusion), then makes the knowledge usable through independent practice. Every proposition and reasoning chain you build is folded into a persistent knowledge graph across sessions.

YourTaich does not rewrite this teaching logic natively. Instead it:

1. **Keeps the full LearnHarness web runtime** (Next.js server, browser UI, plugin host), so teaching, practice, the graph, prompt overrides, cost accounting and community plugins behave exactly as upstream.
2. **Adds a dsh-Go-style mobile shell** in Flutter: onboarding, runtime installation progress, appearance/language, runtime management, remote host switching, a draggable floating handle and a full-screen WebView.
3. **Bundles a PRoot Ubuntu runtime on Android**: Ubuntu 24.04 + Node.js 24 + the YourTaich server, with data in the app's private directory — no root, no Termux.
4. **Redraws the web UI in the dsh-Go visual language**: not a wrapper around the old screens, but a token-level restyle of the top bar, sidebar, conversation stream, composer, settings panels and dialogs — lavender-grey background, white rounded cards, one blue accent, bottom sheets, right-aligned bubbles and a floating input capsule — plus mobile behavior (drawer sidebar, 16px inputs to stop zoom, safe areas, touch targets).
5. **Ships a Simplified Chinese UI plugin**: translation, CJK fonts and typography adjustments are bundled with the runtime (toggleable in Settings), so Chinese users are ready out of the box.

> YourTaich is a derivative work of LearnHarness, not an official release and not endorsed by the upstream authors. Both are licensed **AGPL-3.0-only**.

### Features

| Capability | Status |
| --- | --- |
| Teaching sessions: probe starting point, Mermaid plan, step-by-step explanation and questions | ✅ full runtime |
| Practice sessions: submit reasoning, reveal solution, next problem | ✅ |
| Thinking box, confidence, side questions, citations | ✅ |
| Knowledge graph: automatic extraction, reasoning chains, sources/folders, graph tools | ✅ |
| Note import (Markdown/TXT/PDF, no OCR) | ✅ |
| Models: BYOK API keys, ChatGPT/Copilot/Grok subscriptions, Claude Code CLI, OpenAI-compatible endpoints | ✅ (subscription sign-in uses the web flow) |
| Web search: Tavily / Brave / Exa / Firecrawl / Ollama | ✅ |
| Dictation (Deepgram) | ⚠️ needs WebView microphone permission (see limitations) |
| Core plugins: Flashcards, Coding Questions, Drawing Pad, Rich Code Blocks | ✅ bundled with the runtime, off by default |
| Community plugins (API v1, `plugins/<id>/{dist,data}`) | ✅ unchanged host, upstream/community packages work as-is |
| Themes, prompt overrides, context compaction, cost tables | ✅ |
| dsh-Go-style UI: light/dark presets, rounded cards, bottom sheets, mobile composer | ✅ |
| Simplified Chinese UI plugin (translation, CJK fonts, typography, zh/en switch) | ✅ bundled, enabled by default |
| Phone files / workspace folders (paperclip or floating handle; copied to `/root/imports`, `/root/workspace`) | ✅ local mode |
| Background research / PDF reading / visual annotation | ✅ (server-side) |
| Interactive demos (need Chromium) | ⚠️ no browser in the runtime; degrades gracefully |
| Connect to a computer (same Wi-Fi, HTTP) | ✅ |
| Connect over an SSH tunnel | 🚧 roadmap |
| iOS local runtime | 🚧 roadmap (iOS can use remote mode) |

See [docs/FEATURES.md](docs/FEATURES.md) for the full item-by-item list.

### Architecture

```text
┌────────────────────── Android App (Flutter) ──────────────────────┐
│ Onboarding · Settings hub · Runtime page · Remote page · WebView  │
│        │ MethodChannel / EventChannel        │ http://127.0.0.1  │
│        ▼                                     ▼                    │
│ Kotlin RuntimeManager                        WebView (LearnHarness│
│  ├─ RuntimeInstaller (assets → rootfs)        UI + plugins)       │
│  ├─ RuntimeLauncher (PRoot + Node)                                │
│  └─ RuntimeService (foreground keep-alive)                        │
└──────────────────────────────┬────────────────────────────────────┘
                               │ PRoot (ptrace user-space)
┌──────────────────────────────▼────────────────────────────────────┐
│ Ubuntu 24.04 rootfs (app-private files/runtime/rootfs)            │
│  /opt/node/bin/node                                               │
│  /opt/yourtaich/app/server.js   ← Next.js standalone              │
│  /root/.yourtaich/data          ← chats, graph, settings, plugins    │
│  /root/imports                  ← phone files brought in          │
└───────────────────────────────────────────────────────────────────┘
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for ports, launch arguments and recovery.

### Building from source

#### 1. Run the full YourTaich server on your computer

```powershell
cd server
npm ci
npm run plugins:setup
npm run build
$env:PORT="3000"; $env:HOSTNAME="127.0.0.1"; node .next/standalone/server.js
```

Open `http://127.0.0.1:3000` and configure a model under Settings → Providers.

#### 2. Build the Android APK (with the on-device runtime)

Prerequisites: Flutter 3.50+, JDK 21, Android SDK 36, Python 3.10+.

```powershell
# Assemble the arm64 runtime (downloads Ubuntu/Node/PRoot, 5–15 minutes)
python -I scripts/build-runtime.py

# Build the APK
cd app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

Output: `app/build/app/outputs/flutter-apk/app-release.apk` (~104 MB, with runtime r4).

> Release builds fail, or ship an APK without icon fonts, if the repository path contains non-ASCII characters; copy `app/` to a real ASCII-only directory first (`subst`/junctions are not enough). See [docs/BUILD.md](docs/BUILD.md).

> The runtime archive is 100–200 MB, so the APK is large. First launch extracts it on the phone (1–3 minutes).

#### 3. Remote mode (without the local runtime)

Start the server on your computer with `HOSTNAME=0.0.0.0`, connect the phone and computer to the same Wi-Fi, choose "Connect to my computer" in YourTaich and enter `http://<computer-ip>:3000`.

### Plugin compatibility

- **Unchanged host**: `src/server/plugins.ts`, `plugin-host.ts`, `scripts/plugin-loader.cjs` and `public/plugin-loader.js` match upstream.
- **Core plugins**: shipped in `core-plugins/<id>/` with the runtime; enable them under Settings → Core plugins.
- **Bundled Chinese plugin**: `zh-cn-ui` is packaged as-is at `/opt/yourtaich/builtin-plugins/zh-cn-ui`, copied into the data directory on first start and enabled by default. Once the user disables it, it is not re-enabled.
- **Community plugins**: place them in the runtime data directory at `plugins/<id>/dist/` (on the phone: `/root/.yourtaich/data/plugins/<id>/`), refresh under Settings → Community plugins and enable explicitly (leave Restricted mode first).
- Plugin authors can use the upstream authoring skill and the API v1 types without any YourTaich-specific changes.

See [docs/PLUGINS.md](docs/PLUGINS.md).

### Known limitations

- **Real-device verification scope**: the APK was installed over ADB on an arm64 Android phone, and startup, runtime extraction, the Chinese UI, settings and the file/folder import pickers were verified. Full teaching sessions (which need provider keys) were not exercised end-to-end on the device.
- **Electron-only capabilities**: the native browser bridge for subscription sign-in, auto-update and window controls do not exist in a WebView. Subscriptions still work through the web flow; updates ship as new APKs.
- **File attachments**: the paperclip opens a native picker. Files are copied to `/root/imports`; a selected folder is read through SAF and copied to `/root/workspace` as a restricted workspace. Copying is one-way: changes inside the runtime are not written back to the phone's original folder.
- **Demo execution**: upstream runs interactive demos in Electron's embedded browser. The mobile runtime has no Chromium, so those tools fail or degrade; everything else is unaffected.
- **targetSdk 28**: deliberate, so PRoot can execute binaries from the app's private directory (the same choice Termux and dsh-Go make). Suitable for sideloading/F-Droid, not for Google Play.
- **Dictation**: the WebView needs microphone permission. This version does not request runtime permissions for it yet; confirm the browser permission in system settings first.

### License and corresponding source

- YourTaich and LearnHarness: **AGPL-3.0-only**. The full text is in [LICENSE](LICENSE).
- Upstream: <https://github.com/amosblomqvist/learnharness>
- This repository is the Corresponding Source. When you distribute the APK, provide this repository's address or a written offer alongside it.
- Notices for PRoot (GPL-2.0), Ubuntu Base, Node.js, Flutter and npm dependencies are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- The bundled `zh-cn-ui` plugin is by tamako and is redistributed as-is; upstream ships no license file, so contact the author for redistribution permission.

The names and marks of YourTaich and LearnHarness belong to their respective owners; this project is not an official upstream release.
