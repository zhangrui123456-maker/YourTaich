# 架构

YourTaich 的目标不是重写 LearnHarness，而是**把它完整地放进手机**，再用一层手机原生的外壳解决安装、启动、权限、生命周期和导航。

## 1. 分层

```text
Flutter UI (lib/)
  RootGate ── Onboarding / WebHome / LocalRuntimeGate
  SettingsHub ─ EnginePage / RemoteSettingsPage / AboutPage
  AppState ── RuntimeController
       │ MethodChannel ai.yourtaich/runtime
       │ EventChannel  ai.yourtaich/runtime_events
       ▼
Kotlin (android/app/src/main/kotlin/.../runtime/)
  RuntimeManager       状态机 + 单线程安装/启动
  RuntimeInstaller     assets → rootfs，校验 SHA-256，保留学习数据
  RuntimeLauncher      PRoot 启动 Node + 健康检查 + 日志
  RuntimeService       foreground service，后台保活
       │ ProcessBuilder + ptrace
       ▼
Ubuntu 24.04 rootfs (filesDir/runtime/rootfs)
  /opt/node/bin/node
  /opt/yourtaich/app/server.js        Next.js standalone
  /root/.yourtaich/data               LH_DATA_DIR（含 plugins/）
  /root/.yourtaich/auth.json          LH_AUTH_FILE
  /root/imports                       手机带入的文件
  /root/workspace                     用户选中的本地文件夹（SAF 复制）
       │ http://127.0.0.1:<port>
       ▼
Android WebView
  LearnHarness 浏览器 UI（含插件前端、图谱、教学/练习）
```

### 为什么嵌入 Web 运行时

LearnHarness 的产品面不是一套静态页面，而是一个有状态的 Next.js 服务端：Agent 运行、会话记录、后台任务、知识图谱写入、插件宿主、模型流、成本统计都在服务端；浏览器只做投影。官方社区插件的前端/后端也直接运行在这个宿主里。

因此：

- **重写原生 UI** 会同时失去教学交互、插件 UI、图谱与恢复语义，且无法保证“全部功能”。
- **嵌入完整运行时** 让“全部功能”和“插件兼容”成为结构性保证；手机外壳只负责运行时和壳层体验。

这与 dsh-Go 的“网页模式”一致：原生壳负责 onboarding、运行时、设置、主机切换，WebView 负责产品界面。

## 2. 手机外壳（Flutter）

| 模块 | 文件 | 作用 |
| --- | --- | --- |
| 入口 | `lib/main.dart`, `lib/app.dart` | MaterialApp、主题、语言、根路由 |
| 根门 | `lib/screens/root_gate.dart` | 未完成引导 → Onboarding；本机未运行 → RuntimeGate；否则 → WebHome |
| 引导 | `lib/screens/onboarding/onboarding_flow.dart` | 欢迎 → 选择本机/电脑 → 外观 → 运行时进度；选择本机后立即开始解压（并行等待） |
| 本机门 | `lib/screens/local_runtime_gate.dart` | 安装/启动进度、错误、日志、切到远程 |
| 主页 | `lib/screens/home/web_home.dart` | 全屏 WebView、悬浮玻璃柄、带文件、装插件、返回键、后台恢复重载 |
| 设置 | `lib/screens/settings/*` | 外观/语言、主机切换、运行环境、电脑连接、关于与许可 |
| 状态 | `lib/state/app_state.dart` | SharedPreferences：语言、主题、强调色、主机模式、远程地址 |
| 运行时 | `lib/runtime/runtime_controller.dart` | MethodChannel/EventChannel 封装与状态投影 |
| 设计 | `lib/theme/app_theme.dart`, `lib/widgets/*` | 六种强调色、暗/亮主题、玻璃胶囊、进度光环 |

关键交互：

- **不设底部导航**：Web 应用本身就是主页；悬浮柄是唯一的外壳入口（设置、运行环境、切换主机、重载、浏览器打开、带文件、装插件、关于）。
- **Android 返回键**：先 `canGoBack()`，否则弹出“离开”确认；`SystemNavigator.pop()` 退出。
- **后台恢复**：暂停超过 90 秒后自动重载 WebView，避免 Android 挂起 WebSocket 后界面假死。
- **文件带入**：网页回形针在注入脚本里被接管（桌面端才有的 `window.lh.getPathForFile` 在 WebView 中不存在），点击后弹出原生选择器。选文件用 `file_picker` 复制到 `rootfs/root/imports`；选文件夹走 SAF 的 `ACTION_OPEN_DOCUMENT_TREE`，只读取用户选中的目录树并复制到 `rootfs/root/workspace/<名称>/`，不申请广泛存储权限。随后在 WebView 里对可见的 contenteditable 派发 LearnHarness 自己的 `lh:insert-file-paths` 事件（detail 为 guest 路径数组），复用上游的附件路径语义，不新增上传协议。复制是单向的。
- **插件安装**：选择 `.zip` → 原生解压到 `plugins/<id>/`，校验 `dist/manifest.json` 的 id，保留既有 `data/`。之后在 Web 设置里 Refresh + 启用。

## 3. Android 运行时

### 3.1 安装

`RuntimeInstaller.install()`：

1. 从 `assets/runtime/manifest.json` 读取版本、ABI、归档名、SHA-256、字节数。
2. 流式复制 `assets/runtime/rootfs.tar.xz` 到 cache（进度 0–18%）。
3. 校验 SHA-256；不匹配则删除并报 `runtime_corrupt`。
4. 若已有 rootfs，把 `root/.yourtaich` 复制到 `home.carry`（学习数据跨安装保留）。
5. 用 `XZInputStream + TarArchiveInputStream` 解压到 `staging/`（进度 18–97%），处理目录、符号链接、硬链接、权限位，阻止 zip-slip。
6. 恢复 `home.carry`，确认 `opt/yourtaich/app/server.js` 存在，`staging → rootfs` 原子替换，写 `rootfs.version`。

安装失败不会破坏已有 rootfs。

### 3.2 启动

`RuntimeLauncher.start()` 生成一条 PRoot 命令（等价于 dsh-Go 的模板）：

```text
libproot.so --kill-on-exit --link2symlink --sysvipc -L -0
  --rootfs=<filesDir>/runtime/rootfs --cwd=/root
  -b /dev -b /proc -b /sys -b <rootfs>/var/lib/yourtaich/shm:/dev/shm
  -b /system -b /apex
  /usr/bin/env -i HOME=/root USER=root ... \
    PORT=<free port> HOSTNAME=127.0.0.1 NODE_ENV=production \
    LH_DATA_DIR=/root/.yourtaich/data \
    LH_AUTH_FILE=/root/.yourtaich/auth.json \
    NODE_OPTIONS=--dns-result-order=ipv4first --max-old-space-size=<RAM/3> \
    /opt/node/bin/node /opt/yourtaich/app/server.js
```

宿主进程环境：`PROOT_LOADER`、`PROOT_TMP_DIR`、`PROOT_L2S_DIR`、`LD_LIBRARY_PATH=<nativeLibraryDir>`、`PATH=/system/bin:/system/xbin`。

端口由内核分配（绑定 0 端口后释放），只绑定 `127.0.0.1`。健康检查：先 TCP connect，再 `GET /` 接受 2xx–4xx；预算 180 秒。成功后状态变为 `running(url)`，WebView 加载该 URL。

停止：`destroy()` → 5 秒 → `destroyForcibly()`；`--kill-on-exit` 负责清理 tracee。重启即 stop + start。

### 3.3 前台服务

`RuntimeService` 是 `specialUse` 类型前台服务，只负责让进程存活，不持有 Node 进程本身。启动运行时即启动服务；停止或重置时关闭。这样切到别的 App、锁屏后学习引擎仍在运行。

### 3.4 状态机

```text
unknown → not_installed → installing → installed → starting → running
                                  ↘ error ↗            ↘ stopping → installed
reset: any → not_installed
```

Dart 侧只投影这个状态机；方法调用立即返回当前状态，长任务通过 EventChannel 推送 `{type:"status"|"log"}`。

## 4. 界面层（server 分支）

界面不是“外面套壳”，而是在保留原 DOM、测试钩子与插件挂载点的前提下，按 dsh-Go 的视觉语言重绘。实现分三层：

| 层 | 位置 | 作用 |
| --- | --- | --- |
| 主题 token | `src/core/themes.ts`、`app/globals.css` | 12 色主题生成 CSS 变量；默认 “DSH Go” 浅色与 “DSH Go Night” 深色；字体、圆角、阴影、强调色统一由变量驱动 |
| 皮肤层 | `app/dsh-skin.css` | 约 1300 行手机优先样式：浮动顶栏与标题胶囊、圆形图标按钮、抽屉侧栏与胶囊新建按钮、用户气泡、工具/思考/题目卡、底部输入舱与统计行、设置分组卡与 46×28 开关、底部弹出对话框、图谱/链表面板 |
| 组件微调 | `components/top-bar.tsx`、`components/home.tsx`、`components/settings/*` | 只加类名/少量结构调整（标题胶囊、主题卡两行布局、设置导航换行），不改业务逻辑与测试 id |

设计约束：

- 皮肤样式放在 **unlayered CSS**，可以覆盖 Tailwind utility 层，但选择器只针对 `dsh-*` 类或稳定的 `data-testid`，避免污染插件 DOM。
- 所有颜色、圆角、阴影都读主题变量，切主题/深色时无需重渲染组件。
- 手机断点（≤767.98px）单独处理：设置导航换行、链表面板搜索占满顶栏、对话框改为底部抽屉并加 `env(safe-area-inset-bottom)`。
- 原生 Flutter 外壳使用同一套色板（`lib/theme/app_theme.dart`），WebView 背景与状态栏在明暗主题间同步，避免启动闪白。

早期手机可用性改动（安全区、16px 输入、触控目标、返回键、文件带入）仍然保留：

| 位置 | 改动 |
| --- | --- |
| `app/layout.tsx` | 标题/描述品牌化；`viewport-fit=cover`、`interactiveWidget=resizes-content`、不禁止缩放 |
| `components/sidebar.tsx` | `max-md` 固定抽屉 + 遮罩；手机默认关闭、路由变化自动关闭；`YourTaich` 字标 |
| `app/globals.css` | 安全区变量、禁点击高亮、`overscroll-behavior`、粗指针 16px 输入、触控目标、菜单宽度上限 |
| `components/settings/settings-dialog.tsx` | 手机全屏、导航横向换行 |
| `components/top-bar.tsx` | `min-w-0 overflow-hidden`，避免 360px 溢出 |
| `components/path-input.tsx` | 触屏不自动聚焦（避免一进页面就弹键盘） |

验证（Edge 无头，390×844，2x DPR）：主页、抽屉、教学/练习会话、待答题目、设置六个分页、插件设置、链表面板、提取菜单、底部对话框、深色主题均已截图核对，见 `build/shot-*.png`。

## 5. 存储与数据

| 数据 | 位置（guest） | 位置（host） |
| --- | --- | --- |
| 会话、图谱、设置、主题、提示词覆盖 | `/root/.yourtaich/data` | `filesDir/runtime/rootfs/root/.yourtaich/data` |
| API Key / 订阅凭据 | `/root/.yourtaich/auth.json` | 同上（0600） |
| 社区插件与内置 zh-cn-ui | `/root/.yourtaich/data/plugins/<id>/{dist,data}` | 同上 |
| 带入的文件 | `/root/imports` | 同上 |
| 工作区（SAF 选中的文件夹副本） | `/root/workspace/<名称>` | 同上 |
| 服务端日志 | stdout → logcat/文件 | `filesDir/runtime/logs/server.log` |

数据不会因为 APK 更新而丢失：安装器会搬运 `root/.yourtaich`；重置运行时会删除它（UI 有明确警告）。

## 6. 安全边界

- 服务端只监听 `127.0.0.1`；WebView 也只加载该源。远程模式是用户显式输入地址。
- 插件与上游定义一致：**受信任的本地代码**，不是沙箱。安装前确认来源。
- 明文 HTTP 仅用于回环与用户指定的局域网主机（`network_security_config.xml`）。
- `targetSdk 28` 是 PRoot 能执行应用私有目录二进制的必要条件；代价是不能上 Google Play。若未来要上架，需要改为 `linker64` 方案或把运行时移出私有目录。

## 7. 与 dsh-Go 的对应关系

| dsh-Go | YourTaich |
| --- | --- |
| RootGate / 引导并行解压 | 同构 |
| 网页模式（WebView + 悬浮柄） | 同构 |
| dsh-Go 的卡片/胶囊/底部面板视觉语言 | 在 WebView 内以 `dsh-skin.css` + 主题 token 重新实现 |
| PRoot Ubuntu + Node + 官方引擎 | PRoot Ubuntu + Node + LearnHarness |
| Kotlin RuntimeInstaller/Launcher/Service | 同构（简化版） |
| 主机切换 / SSH | v1 为局域网 HTTP；SSH 在路线图 |
| 主题包 / Live2D / 宠物 | 未移植（不属于学习功能） |
| 运行时随 APK 升级 | 当前随 APK 重装；分层升级在路线图 |
