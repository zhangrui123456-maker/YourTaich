# 构建

## 前置

| 工具 | 版本（本次验证） | 说明 |
| --- | --- | --- |
| Node.js | 24.x | 构建服务端与插件 |
| Python | 3.10+ | 组装运行时（只用标准库） |
| Flutter | 3.50.2 stable | Android 外壳 |
| JDK | 21（Temurin/Microsoft） | Gradle 9.9.3 与 AGP 9.3.1 |
| Android SDK | platform 35、build-tools 35 | `ANDROID_HOME` 指向 SDK |
| 磁盘 | ≥ 5 GB | 服务端 300 MB + 运行时缓存/输出 |

> **Java 版本**：AGP 9.x 需要 JDK 17+；本仓库用 JDK 21 验证。`JAVA_HOME` 必须指向 JDK，而不是 JRE。

## 1. 服务端

```powershell
cd server
npm ci
npm run plugins:setup
npm run build
node scripts/build-server.mjs
```

产物：`server/.next/standalone/`（含 `server.js`、traced `node_modules`、`public/`、`.next/static`、`core-plugins/`、`scripts/plugin-loader.cjs`）。

运行：

```powershell
$env:PORT="3000"
$env:HOSTNAME="127.0.0.1"
$env:LH_DATA_DIR="$PWD\data"
$env:LH_AUTH_FILE="$PWD\auth.json"
node .next/standalone/server.js
```

> `npm run build` 会先构建核心插件与 authoring skill。插件的 `minAppVersion` 会与 `package.json` 版本比较——**不要把 `version` 改得比上游低**（本仓库保持 0.8.0）。

## 2. 组装 Android 运行时

```powershell
python -I scripts/build-runtime.py
```

它会：

1. 下载（缓存到 `runtime/cache/`）：
   - Ubuntu Base 24.04.5 arm64（华为云镜像）
   - Node.js 24.22.1 linux-arm64（npmmirror）
   - Termux PRoot 5.1.107.104 / libtalloc 2.5.0 / libandroid-shmem 0.7
   - `@napi-rs/canvas-linux-arm64-gnu`、`@resvg/resvg-js-linux-arm64-gnu`
2. 流式重组 rootfs（不落地解压，避开 Windows 符号链接限制）：
   - Ubuntu 用户态
   - `/opt/node`
   - `/opt/yourtaich/app`（Next standalone）
   - `/opt/yourtaich/builtin-plugins/zh-cn-ui`（内置简体中文界面插件，启动时复制进数据目录）
   - arm64 原生 npm 包
   - `/etc/profile.d/yourtaich.sh`、`/usr/local/bin/{node,npm,npx,yourtaich}`
   - `/root/.yourtaich/{data,auth.json,logs,plugins}`、`/root/imports`、`/root/workspace`
3. 写出：
   - `app/android/app/src/main/assets/runtime/rootfs.tar.xz`
   - `app/android/app/src/main/assets/runtime/manifest.json`（版本、SHA-256、大小）
   - `app/android/app/src/main/jniLibs/arm64-v8a/libproot.so`（已把 `libtalloc.so.2` 的 DT_NEEDED 补丁为 `libtalloc.so`）、`libproot-loader.so`、`libtalloc.so`、`libandroid-shmem.so`

压缩使用 xz preset 6，500 MB 左右输入通常需要 5–15 分钟（取决于 CPU）。

组装后可确认归档里带有内置插件：

```powershell
tar -tJf app/android/app/src/main/assets/runtime/rootfs.tar.xz | Select-String "builtin-plugins/zh-cn-ui/dist/manifest.json"
```

## 3. 构建 APK

```powershell
cd app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

产物：`app/build/app/outputs/flutter-apk/app-release.apk`（本次约 104 MB，运行时 r4）。

- Flutter 引擎与 AOT 产物只构建 arm64-v8a；少数插件仍会在 APK 里带几十 KB 的其他 ABI 库，不影响运行。
- `release` 优先读取 `app/android/key.properties` 指向的 keystore；文件不存在时回退 debug keystore，便于新克隆直接构建。发布构建请自行生成 keystore（`keytool -genkeypair`）并妥善备份：`key.properties` 与 `*.jks` 均已被 gitignore。
- `minSdk 26`、`targetSdk 28`（PRoot 需要；见 README 限制）。因此 release lint 的 `ExpiredTargetSdkVersion` 被有意关闭（`lint.checkReleaseBuilds = false`），这是侧载构建，不上 Google Play。
- `compileSdk 36`（`file_picker` 等依赖的最低要求）。
- `android:extractNativeLibs="true"`、`useLegacyPackaging = true`，确保 PRoot 二进制落到 `nativeLibraryDir`。
- `rootfs.tar.xz` 以 Stored 方式打包（`androidResources.noCompress`），避免二次压缩。

### 中文 / 非 ASCII 路径

Gradle 阶段已用 `android.overridePathCheck=true` 放行；但 **Flutter 的 release AOT 快照器和资产打包**在 Windows 上无法正确处理含中文的路径：`app.dill` 读取失败，即使构建“成功”，`flutter_assets` 也可能为空，装到手机上表现为文字正常、图标全部变成方框。`subst` 映射盘符并不能可靠绕过（路径会被规范化回中文真实路径）。

请把项目复制到一个**纯英文的真实目录**再构建（`subst`/junction 不算）：

```powershell
robocopy "E:\逆向工程\YourTaich\app" "E:\yt-build\app" /E /XD build .dart_tool .gradle
cd E:\yt-build\app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

构建完成后检查 APK 里确实有字体与资产清单，再分发：

```powershell
unzip -l app-release.apk | findstr /I "FontManifest materialicons"
```

APK 仍可复制回原仓库的 `app/build/app/outputs/flutter-apk/`。

### 依赖下载慢

项目已配置阿里云 Maven 镜像（`android/settings.gradle.kts`、`android/build.gradle.kts`），Gradle 分发包指向腾讯云镜像（`gradle-wrapper.properties`）。Flutter 侧可用：

```powershell
$env:PUB_HOSTED_URL="https://pub.flutter-io.cn"
$env:FLUTTER_STORAGE_BASE_URL="https://storage.flutter-io.cn"
```

## 4. 验证

### 服务端冒烟

```powershell
# 另开终端
curl http://127.0.0.1:3000/
curl http://127.0.0.1:3000/api/chats
```

预期：首页 200，`/api/chats` 返回 `{"chats":[]}`。

### 手机布局冒烟（可选）

安装 Edge 后：

```powershell
node build/smoke-mobile.cjs
```

会以 390×844、触屏、2x DPR 打开首页/抽屉/新建/设置，输出尺寸断言与 `build/shot-*.png`。

### APK 安装

```powershell
adb install -r app/build/app/outputs/flutter-apk/app-release.apk
```

首次启动会解压运行时；请预留约 1 GB 空间。安装后：

1. 选择“在本机运行” → 等待进度（可切到设置页）。
2. 进入 Web 设置 → Providers，配置模型。
3. 开始教学/练习。
4. 悬浮柄 → 运行环境，可查看日志、重启、重置。

## 5. 常见问题

| 现象 | 原因 / 处理 |
| --- | --- |
| `runtime_missing` | APK 没有打包 `assets/runtime/`。先运行 `build-runtime.py`，再重建 APK。 |
| `runtime_corrupt` | 归档 SHA-256 不匹配；删除缓存重新组装。 |
| 启动 180 秒超时 | 查看运行环境 → 日志；常见为 Node 原生模块缺失或 rootfs 权限。确认 `jniLibs` 中有 `libproot.so` 等。 |
| `Requires LearnHarness x.y.z or newer` | `server/package.json` 的版本低于插件 `minAppVersion`。保持 ≥ 0.8.0。 |
| Gradle 卡在下载 | 检查 `D:\GradleRepository`（或 `~/.gradle`）与镜像；本机曾用 `GRADLE_USER_HOME=D:\GradleRepository`。 |
| Gradle 编译中途“静止”，日志停在某个 task | Gradle 9.5 的 included build（Flutter 的 Gradle 插件）worker 死锁（[gradle/gradle#37613](https://github.com/gradle/gradle/issues/37613)）。本项目已改用 9.9.3（含修复）；若仍出现，停止 daemon 后重试，并保留 `kotlin.incremental=false`。 |
| `Your project path contains non-ASCII characters` | 项目路径含中文。仓库已在 `android/gradle.properties` 设置 `android.overridePathCheck=true`；如仍失败，把仓库移到纯英文路径。 |
| `Could not close incremental caches` | 中文路径下 Kotlin 增量缓存无法关闭。仓库已设置 `kotlin.incremental=false`；若仍出现，执行 `./gradlew clean` 后重建。 |
| `SSL peer shut down incorrectly` / Maven Central 超时 | 项目镜像只覆盖插件与项目仓库；Flutter 自带的 Gradle 插件构建也会解析依赖。可在 `~/.gradle/init.d/` 加一个 `beforeSettings` 脚本，把阿里云仓库同时加入 `dependencyResolutionManagement.repositories`。 |
| 设置页仍是旧布局 | 修改 server 后必须重新 `npm run build` + `build-server.mjs` + 重新组装运行时。 |
| 模拟器无法跑 PRoot | 使用真机；许多模拟器内核/ABI 不支持 ptrace 或 arm64 二进制。 |

## 6. 目录与产物

```text
runtime/cache/     下载缓存（可删）
runtime/work/      rootfs.tar.xz 中间产物（可删）
app/android/app/src/main/assets/runtime/   最终运行时（可提交 Git LFS 或发布为附件）
app/build/app/outputs/flutter-apk/         APK
build/             日志与截图（gitignore）
```

> 运行时归档通常 100–200 MB。不要直接提交到普通 Git；使用 Git LFS 或作为 Release 资产，并在仓库内提供校验和。
