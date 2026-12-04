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

# WIN32：Windows 上生成 GUI 子系统程序，双击不弹控制台黑框。
# MACOSX_BUNDLE：macOS 上生成 .app 包，双击文件关联才可能生效（需要 bundle + Info.plist）。
add_executable(StudyPlayer WIN32 MACOSX_BUNDLE
    src/main.cpp
    src/singleinstance.cpp
    src/singleinstance.h
    qml.qrc
)

if (APPLE)
    # Info.plist 声明了 .mp4（UTI public.mpeg-4）关联，等价于 Windows 的注册表
    set_target_properties(StudyPlayer PROPERTIES
        MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/packaging/macos/Info.plist"
        MACOSX_BUNDLE_BUNDLE_NAME "StudyPlayer"
        MACOSX_BUNDLE_GUI_IDENTIFIER "io.github.wzszu.studyplayer"
        MACOSX_BUNDLE_SHORT_VERSION_STRING "0.1.0"
    )
endif()

target_link_libraries(StudyPlayer PRIVATE
    Qt5::Core
    Qt5::Gui
    Qt5::Qml
    Qt5::Quick
    Qt5::Multimedia
)
