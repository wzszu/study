cmake_minimum_required(VERSION 3.16)

project(StudyPlayer
    VERSION 0.1.0
    DESCRIPTION "A simple video player built with Qt 5 / QML, the first step toward a video editor"
    LANGUAGES CXX
)

set(CMAKE_CXX_STANDARD 14)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_AUTOUIC ON)

# 源码是 UTF-8（含中文注释）。MSVC 默认按系统代码页读取，
# 中文系统上会被当成 GBK 解析出错误，必须显式指定 /utf-8。
if (MSVC)
    add_compile_options(/utf-8)
endif()

# 需要安装 Qt 5 的 Multimedia 模块（播放器依赖它）
find_package(Qt5 REQUIRED COMPONENTS Core Gui Qml Quick Multimedia)

# WIN32：生成 Windows GUI 子系统程序（而不是控制台程序），
# 否则双击 exe 会额外弹出一个黑色命令行窗口。
add_executable(StudyPlayer WIN32
    src/main.cpp
    src/singleinstance.cpp
    src/singleinstance.h
    qml.qrc
)

target_link_libraries(StudyPlayer PRIVATE
    Qt5::Core
    Qt5::Gui
    Qt5::Qml
    Qt5::Quick
    Qt5::Multimedia
)
