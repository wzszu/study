# 简易播放器（Study Player）

![CI](https://github.com/wzszu/study/actions/workflows/build.yml/badge.svg)

一个基于 **Qt 5 + QML** 的简易视频播放器，是「视频剪辑软件」项目的第一步。目标是先跑通播放、暂停、进度拖动、音量控制、拖拽打开等基础能力，再逐步加入剪辑功能。

## 功能

- 打开本地视频文件（mp4 / mkv / avi / mov 等）
- 播放 / 暂停 / 停止
- 进度条拖动跳转，显示当前 / 总时长
- 音量调节
- 拖拽视频文件到窗口直接播放

## 技术栈

- Qt 5（5.12+，依赖 Multimedia 模块）
- C++（入口 `main.cpp`）+ QML / Qt Quick（界面）
- CMake 构建
- Qt Multimedia（`MediaPlayer` / `VideoOutput`）

## 目录结构

```
study/
├── CMakeLists.txt      # CMake 构建脚本
├── src/
│   └── main.cpp        # 程序入口，加载 QML 界面
├── qml/
│   └── Main.qml        # 播放器界面与交互逻辑
├── qml.qrc             # QML 资源文件
└── README.md
```

## 环境要求

- Qt 5.12 或更高（安装时勾选 **Qt Multimedia** 组件）
- CMake 3.16+
- 编译器：MinGW 或 MSVC（Qt Creator 会自动检测 kit）

## 构建与运行

**推荐用 Qt Creator**：

1. Qt Creator → 文件 → 打开文件或项目 → 选择 `CMakeLists.txt`
2. 选择一个可用的 Kit（MinGW / MSVC）
3. 点击左下角 ▶ 运行

命令行（可选，需要 Qt 和编译器已在 PATH 中）：

```bash
cmake -B build -DCMAKE_PREFIX_PATH="C:/Qt/5.15.2/mingw81_64"
cmake --build build
```

## 双击 .mp4 打开（Windows）

程序支持从命令行接收文件路径：双击关联的 .mp4 时，资源管理器会用
`StudyPlayer.exe "C:\xx\video.mp4"` 启动程序，`main.cpp` 取出 `argv[1]`
并通过 `startupFile` 传给 QML 自动播放。

**本地开发验证**（不注册关联也能测）：

```bash
build\StudyPlayer.exe "C:\path\to\video.mp4"
```

**注册文件关联**（只写当前用户 `HKCU`，不需要管理员）：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\register-file-association.ps1 -ExePath "E:\study\build\StudyPlayer.exe"
```

卸载关联：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\unregister-file-association.ps1
```

> Windows 10/11 对 .mp4 这类常见扩展名有「用户默认应用（UserChoice）」保护。
> 若双击仍打开别的播放器：右键 → 打开方式 → 选择其他应用 → StudyPlayer →
> 勾选「始终使用此应用」，只需设置一次。

**发布版**用 Inno Setup 安装包完成同样的事：`packaging/StudyPlayer.iss` 的
`[Registry]` 段在安装时写入与脚本完全相同的键（对应 Studio 安装包写 `.insv` 关联的做法）。

### 单实例（同一个窗口复用）

程序已运行时再双击视频，**不会开第二个进程**：

1. 主实例用 `QSharedMemory` 标记自己，并 `QLocalServer::listen()` 一个按「应用名 + 用户名」
   哈希出来的套接字名（防止多用户互相干扰）
2. 第二个进程创建共享内存失败 → 通过 `QLocalSocket` 把文件路径发给主实例 → 自己退出
3. 主实例收到路径 → 若界面已就绪直接播放并激活窗口；**若界面还没加载完**，
   先缓存（对应 Studio 的 `delay_open_files_`），等 QML 就绪后再投递

崩溃残留在共享内存里的「假主实例」也能识别：连接探测失败时清理残留段并接管。

## CI/CD 自动打包（Windows + macOS）

GitHub Actions 在每次 push / PR / 手动触发时并行构建两个平台：

```
Windows                         macOS
安装 Qt 5.15.2                 安装 Qt 5.15.2（clang_64，先装 Rosetta）
→ CMake 编译                   → CMake 编译 .app
→ windeployqt                  → macdeployqt
→ 打包 zip                     → ad-hoc 签名
→ Inno Setup 安装包            → 打 dmg
→ 上传 artifact                → 上传 artifact
```

打 **`v*` tag** 时会额外运行 Release 任务，把两平台的产物自动发布到 GitHub Release：

```bash
git tag v0.1.0
git push origin v0.1.0
```

- 工作流文件：[.github/workflows/build.yml](.github/workflows/build.yml)
- 安装包脚本：[packaging/StudyPlayer.iss](packaging/StudyPlayer.iss)
- 产物（Actions → 某次运行 → Artifacts / Releases）：
  - `StudyPlayer-windows-x64.zip`：解压即用
  - `StudyPlayer-windows-x64-installer`：安装包，装完即可双击 .mp4 打开
  - `StudyPlayer-macOS-dmg`：dmg，内含未公证的 ad-hoc 签名 app（他人机器需右键打开）
- 版本号：tag `v0.1.0` 自动取 `0.1.0`；非 tag 构建默认 `0.1.0`

> macOS 任务使用 x86_64 的 Qt 5.15.2（Apple Silicon 上经 Rosetta 运行）；
> 正式对外分发仍需 Developer ID 签名 + 公证，详见下文。

## 双击 .mp4 打开（macOS）

macOS 没有注册表，机制完全不同：

| | Windows | macOS |
|---|---|---|
| 关联声明在哪 | 注册表 `HKCU\Software\Classes\.mp4` | `.app/Contents/Info.plist` 的 `CFBundleDocumentTypes` |
| 声明什么 | 扩展名 → ProgID → 命令行 | 文档类型（UTI，如 `public.mpeg-4`）→ 角色/优先级 |
| 怎么把路径给程序 | 命令行参数 `"%1"` | **`QFileOpenEvent` 事件**（不是参数） |
| 程序已在运行时 | 会起第二个进程，靠 IPC 转交 | LaunchServices 直接把事件投给已运行实例，**天然单实例** |
| 用什么工具写关联 | 安装包 / 脚本 / `reg add` | 安装包里的 Info.plist；用户用「打开方式」确认默认 |

代码里对应两处：

- [packaging/macos/Info.plist](packaging/macos/Info.plist)：声明 `public.mpeg-4` / `public.movie`，
  `LSHandlerRank=Alternate`（出现在「打开方式」中，不强抢默认）
- [src/main.cpp](src/main.cpp)：`Application` 子类拦截 `QFileOpenEvent`，把文件路径
  转给与 Windows 相同的 `deliverToQml()` 流程（界面未就绪时同样先缓存）

### 构建与运行

```bash
cmake -S . -B build -DCMAKE_PREFIX_PATH="$HOME/Qt/5.15.2/clang_64"
cmake --build build
open build/StudyPlayer.app            # 直接启动
open -a build/StudyPlayer.app "/path/to/video.mp4"   # 模拟双击投递文件
```

### 设为 .mp4 默认打开方式

1. 把 `StudyPlayer.app` 拖进「应用程序」文件夹（LaunchServices 需要它有个稳定的位置）
2. Finder 里右键任意 .mp4 → **打开方式** → **其他…** → 选中 StudyPlayer.app →
   勾选「始终以此方式打开」
3. 之后双击 .mp4 即由本程序打开；程序已运行时是切到前台并直接播放，不会新开实例

> 本地自编译的 .app 未签名，首次运行若被 Gatekeeper 拦截：
> 右键 → 打开，或在「系统设置 → 隐私与安全性」里点「仍要打开」。
> 对外分发时需要 Developer ID 签名 + notarization。

### 打包（脚本 / macdeployqt）

一条命令完成：编译 → `macdeployqt` 拷入 Qt 框架 → 签名 → 打 DMG。

```bash
./scripts/package-mac.sh
# 或指定参数
QT_PATH=~/Qt/5.15.2/clang_64 VERSION=0.2.0 ./scripts/package-mac.sh

# 有 Developer ID 证书时（可分发，避免 Gatekeeper 拦截）
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/package-mac.sh
```

产物：

- `build-mac/StudyPlayer.app`
- `dist-mac/StudyPlayer-0.1.0.dmg`（内含 app + 「Applications」快捷方式，拖拽安装）

手工等价步骤：

```bash
cmake -S . -B build-mac -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$QTDIR"
cmake --build build-mac
"$QTDIR/bin/macdeployqt" build-mac/StudyPlayer.app -always-overwrite
codesign --force --deep --sign - build-mac/StudyPlayer.app     # 本地自测用 ad-hoc 签名
hdiutil create -volname StudyPlayer -srcfolder <含 .app 与 Applications 链接的目录> -ov -format UDZO StudyPlayer.dmg
```

### 分发到别人的 Mac 上需要什么

| 场景 | 做法 |
|---|---|
| 只在自己机器跑 | ad-hoc 签名（默认 `-`），首次右键 → 打开 |
| 发给别人（推荐） | Apple 开发者账号的 **Developer ID** 证书签名 + **notarization（公证）**，否则对方会看到「无法验证开发者」 |
| 公证 | `xcrun notarytool submit xxx.dmg --apple-id <id> --team-id <team> --password <app 专用密码> --wait`，成功后 `xcrun stapler staple xxx.dmg` |

其他注意点：

- **架构**：Qt 5.15.2 的 `clang_64` 是 x86_64，在 Apple Silicon 上通过 Rosetta 2 运行；
  原生 arm64/通用二进制需要 Qt 6 或自行编译 Qt 5.15。
- Qt 5.15 官方安装器在 macOS 上同样需要登录 Qt 账号；用过之后脚本会自动找到 `~/Qt/5.15.2/clang_64`。
- 本项目 CI 目前只覆盖 Windows；macOS 构建需要一台 Mac（或 macOS runner）。

## 本地打包（不走 GitHub，适合网络慢的环境）

一键脚本，效果与 CI 完全相同：CMake 编译 → `windeployqt` → zip →（可选）Inno 安装包。

```bash
# 命令行
scripts\package-win.bat

# 或直接调 PowerShell（支持参数）
powershell -ExecutionPolicy Bypass -File scripts\package-win.ps1 -Version 0.2.0 -Clean
```

参数：

| 参数 | 作用 |
|---|---|
| `-QtPath` | 指定 Qt 目录；默认取 `$env:QTDIR`，否则自动找 `C:\Qt\5.*\msvc*_64` 最新版 |
| `-Version` | 安装包版本号，默认 `0.1.0` |
| `-SkipInstaller` | 只打 zip，不编安装包 |
| `-Clean` | 先清空 `build-package/`、`dist/` |

产物：

- `StudyPlayer-windows-x64.zip` —— 解压即用
- `dist-installer\StudyPlayer-<版本>-setup.exe` —— 需要先装 Inno Setup（6 或 7 均可，
  脚本会自动选已安装的最高版本）：
  ```powershell
  winget install -e --id JRSoftware.InnoSetup
  ```
  没装时脚本会跳过安装包并给出提示，zip 不受影响。

脚本本身用 CMake 默认生成器（自动选本机 Visual Studio），无需手动配置 vcvars 环境。

## 后续规划（Roadmap）

- [ ] 播放列表 / 多文件切换
- [ ] 逐帧前进后退、截图帧
- [ ] 时间轴与裁剪（in / out 点）
- [ ] 多段拼接、转场
- [ ] 导出（基于 FFmpeg）

## 说明

本项目是简历项目「视频剪辑软件」的起始仓库，每个功能都会以真实可运行的代码落地。
