# 第三方组件与许可

YourTaich 自身与所包含的 LearnHarness 代码以 **AGPL-3.0-only** 发布。完整文本见 [`LICENSE`](LICENSE)。

分发 APK 时，AGPL §13 要求向通过网络与之交互的用户提供对应源码。本仓库即对应源码，地址为 <https://github.com/zhangrui123456-maker/YourTaich>；请在应用“关于 → 源代码”中保留仓库地址，或随分发物提供书面要约。

## 应用与服务端

| 组件 | 许可 | 说明 |
| --- | --- | --- |
| LearnHarness | AGPL-3.0-only | 上游 <https://github.com/amosblomqvist/learnharness>，Copyright Amos Blomqvist 及贡献者 |
| dsh-Go | AGPL-3.0-only | 手机交互与视觉参考 <https://github.com/ccch1mneyyy/dsh-Go>；YourTaich 的 WebView 皮肤与布局为重新实现，未复制其 Flutter 源码 |
| zh-cn-ui LearnHarness 插件 | 未提供许可证文件 | 作者 tamako；原样打包，版权归原作者。再分发前请向作者确认授权 |
| YourTaich 修改 | AGPL-3.0-only | 本仓库 |
| Next.js / React / React DOM | MIT | 服务端与 UI |
| Node.js | MIT 及 OpenSSL/ICU 等通知 | 运行时 `/opt/node` |
| Ubuntu Base 24.04 | 各包各自许可（GPL/LGPL/BSD/MIT 等） | `/usr/share/doc/*/copyright` 随 rootfs 保留 |
| PRoot | GPL-2.0 | Termux 构建；源码 <https://github.com/termux/proot> |
| libtalloc | LGPL-3.0-or-later（以 Termux 包为准） | Android 运行时 |
| libandroid-shmem | Apache-2.0（以 Termux 包为准） | Android 运行时 |
| XZ for Java (`org.tukaani:xz`) | 0BSD | APK 内解压 |
| Apache Commons Compress | Apache-2.0 | APK 内解压 |
| Flutter | BSD-3-Clause | 手机外壳 |
| Dart 及 pub 依赖 | 各自许可 | `flutter pub deps` / Flutter LicenseRegistry |
| webview_flutter / shared_preferences / file_picker / url_launcher / package_info_plus / http / path_provider | BSD/Apache/MIT（各自） | 手机外壳 |
| `@napi-rs/canvas` | MIT | PDF/图像渲染 |
| `@resvg/resvg-js` | MPL-2.0 | SVG 渲染 |
| `@silvia-odwyer/photon-node` | Apache-2.0 | 图像处理（WASM） |
| 其他 npm 依赖 | 各自许可 | 随 standalone `node_modules` 保留其 LICENSE 文件 |

## 名称与标识

- “LearnHarness” 名称与标识归上游作者所有。
- “dsh-Go” 名称与标识归其作者所有；本项目仅参考其交互与视觉方向。
- “YourTaich” 为本项目名称。
- 本项目不是 LearnHarness 官方发行版，未获上游背书。

## 对应源码

- YourTaich：<https://github.com/zhangrui123456-maker/YourTaich>
- LearnHarness：<https://github.com/amosblomqvist/learnharness>
- dsh-Go：<https://github.com/ccch1mneyyy/dsh-Go>
- PRoot：<https://github.com/termux/proot>
- Termux 包：<https://github.com/termux/termux-packages>
- Ubuntu Base：<https://cdimage.ubuntu.com/ubuntu-base/>
- Node.js：<https://nodejs.org/>

如某个依赖的 LICENSE 文件未随运行时保留，请在发布前补齐；`/opt/yourtaich/licenses/` 已放置 LearnHarness 许可证与 NOTICE。
