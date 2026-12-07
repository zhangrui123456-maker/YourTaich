# 插件兼容

YourTaich 不重新实现插件系统。它运行的是 LearnHarness 的插件宿主，因此 **API v1 的官方与社区插件无需修改**。

## 兼容性结论

| 层 | 是否改动 | 说明 |
| --- | --- | --- |
| 公共契约 `src/core/plugins.ts`、`plugin-ui.ts`、`plugin-questions.ts`、`plugin-problems.ts`、`plugin-submissions.ts`、`plugin-view-context.ts`、`plugin-tree.ts` | 否 | 与 LearnHarness 0.8.0 相同 |
| 服务端宿主 `src/server/plugins.ts`、`plugin-host.ts` | 否 | 同一套生命周期/权限/数据路径 |
| 外部后端加载 `scripts/plugin-loader.cjs` | 否 | 随 standalone 打包 |
| 浏览器加载 `public/plugin-loader.js`、`components/plugin-manager.ts` | 否 | 随 standalone 打包 |
| 核心插件选择 `core-plugins.json` | 否 | Flashcards、Coding Questions、Drawing Pad、Rich Code Blocks |
| 数据目录 | 环境变量 | `LH_DATA_DIR=/root/.yourtaich/data` |

因此插件的 `minAppVersion` 检查、Restricted mode、启用状态、`plugins-changed` 事件、后端 CommonJS 加载、前端 ES module 加载、插件数据目录等行为都与上游一致。

## 目录

```text
<learning data>/
  plugins/
    <plugin-id>/
      dist/           # 必需：manifest.json, main.js, backend.cjs, styles.css, assets/
      data/           # 插件持久数据（升级时保留）
  core-plugin-data/
    <core-id>/        # 核心插件的可写数据
```

手机上 `<learning data>` 是：

```text
/data/data/ai.yourtaich.yourtaich/files/runtime/rootfs/root/.yourtaich/data
```

应用私有目录无法被普通文件管理器访问，所以 YourTaich 提供 **ZIP 导入**。

## 安装社区插件（手机）

1. 在电脑上按上游 [plugin-authoring](https://github.com/amosblomqvist/learnharness/blob/main/docs/plugin-authoring.md) 构建插件，得到 `dist/` 内容。
2. 打包成 ZIP：
   - **推荐**：ZIP 根目录直接包含 `dist/manifest.json`；
   - 也支持 GitHub 源码包那种“一个顶层文件夹 + dist/”的结构。
3. 在 YourTaich 主页点左下角玻璃柄 → **安装社区插件（.zip）**。
4. 打开 Web 设置（侧栏 → Settings → Community plugins），退出 Restricted mode，点 **Refresh**，启用插件。
5. 修改已加载插件代码后需要重启运行时（运行环境 → 重启），与上游一致。

原生导入会：

- 拒绝 zip-slip、超过 2 万条目或 200 MB 的解压内容；
- 校验 `dist/manifest.json` 的 `id`（小写字母/数字/连字符）；
- 把包内容复制到 `plugins/<id>/`；
- 若已存在同名插件，保留其 `data/`，替换代码；
- 不自动启用任何插件（与上游的安全默认一致）。

## 核心插件

四个核心插件随运行时打包在 `core-plugins/<id>/`，由 `core-plugins.json` 选择：

- `flashcards`
- `coding-questions`
- `drawing-pad`
- `rich-code-blocks`

它们默认关闭；在 **Settings → Core plugins** 启用。核心 ID 保留，社区包使用同名 ID 会被跳过并显示诊断（上游行为）。

## 内置中文界面插件（zh-cn-ui）

APK 额外内置一个社区插件 `zh-cn-ui`（简体中文界面、中文字体与排版适配、一键中英切换）：

- 只读副本位于 rootfs 的 `/opt/yourtaich/builtin-plugins/zh-cn-ui/`；
- 每次启动时 `BuiltinPlugins.ensure()` 比较版本，把 `dist/` 复制（或升级）到 `/root/.yourtaich/data/plugins/zh-cn-ui/dist/`；
- 仅在 `plugins-state.json` 中**从未出现过**该条目时写入 `"zh-cn-ui": true`，并补上 `communityEnabled: true`，因此首次启动即自动启用；用户在 Settings → Community plugins 关闭后，后续启动不会重新打开；
- 插件数据目录 `plugins/zh-cn-ui/data/` 与普通社区插件一致，升级不丢数据；
- 插件代码原样打包，未针对 YourTaich 修改。

> `zh-cn-ui` 来自用户本机 LearnHarness 数据目录中已安装的插件（作者 tamako），上游未随包提供 LICENSE。若你要再分发包含该插件的 APK，请先向作者确认授权。

## 插件作者

无需为 YourTaich 做任何适配：

- 使用上游的 authoring skill / API v1 类型；
- 构建到 `dist/`，后端保持 Node 内置模块 external；
- 需要的能力（学习记录读取、模型调用、managed agents、workers、文档转换、UI 控件、渲染器）都由宿主提供；
- 插件代码是**受信任的本地代码**，不是沙箱。请只安装你信任的插件。

## 已验证 / 待验证

- 宿主代码保持上游原样，构建产物包含 `core-plugins/`、`scripts/plugin-loader.cjs`、`public/plugin-loader.js`。
- 服务端冒烟已确认插件 HTTP 路由存在（`/api/plugins`、`/api/plugins/[id]/call` 等）。
- 真机上的完整启用/运行链路（含 Node 后端加载）需要在 Android arm64 设备上做最终验收。
