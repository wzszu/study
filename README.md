# 简易播放器（Study Player）

![Windows Build](https://github.com/wzszu/study/actions/workflows/build-windows.yml/badge.svg)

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

## CI/CD 自动打包

使用 GitHub Actions，在每次 push / PR / 手动触发时自动在 Windows 上完成：

```
安装 Qt 5.15.2 → CMake 编译 → windeployqt 收集依赖
  → 打包 zip（免安装版）
  → Inno Setup 编译安装包（安装时写入 .mp4 文件关联）
  → 两个产物上传 artifact
```

- 工作流文件：[.github/workflows/build-windows.yml](.github/workflows/build-windows.yml)
- 安装包脚本：[packaging/StudyPlayer.iss](packaging/StudyPlayer.iss)
- 产物下载：仓库 Actions 页 → 某次运行 → Artifacts
  - `StudyPlayer-windows-x64.zip`：解压即用
  - `StudyPlayer-windows-x64-installer`：安装包，装完即可双击 .mp4 打开
- 版本号：工作流里的 `APP_VERSION`（通过 `/DAppVersion` 传给 Inno Setup）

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
