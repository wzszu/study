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

# 需要安装 Qt 5 的 Multimedia 模块（播放器依赖它）
find_package(Qt5 REQUIRED COMPONENTS Core Gui Qml Quick Multimedia)

add_executable(StudyPlayer
    src/main.cpp
    qml.qrc
)

target_link_libraries(StudyPlayer PRIVATE
    Qt5::Core
    Qt5::Gui
    Qt5::Qml
    Qt5::Quick
    Qt5::Multimedia
)
