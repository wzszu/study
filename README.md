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

## CI/CD 自动打包

使用 GitHub Actions，在每次 push / PR / 手动触发时自动在 Windows 上完成：安装 Qt 5.15.2 → CMake 编译 → `windeployqt` 收集依赖 → 打包 zip → 上传 artifact。

- 工作流文件：[.github/workflows/build-windows.yml](.github/workflows/build-windows.yml)
- 产物下载：仓库 Actions 页 → 某次运行 → Artifacts 里下载 `StudyPlayer-windows-x64.zip`

## 后续规划（Roadmap）

- [ ] 播放列表 / 多文件切换
- [ ] 逐帧前进后退、截图帧
- [ ] 时间轴与裁剪（in / out 点）
- [ ] 多段拼接、转场
- [ ] 导出（基于 FFmpeg）

## 说明

本项目是简历项目「视频剪辑软件」的起始仓库，每个功能都会以真实可运行的代码落地。
