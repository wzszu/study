import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12
import QtQuick.Dialogs 1.3
import QtMultimedia 5.12

ApplicationWindow {
    id: window
    visible: true
    width: 960
    height: 600
    minimumWidth: 640
    minimumHeight: 400
    title: qsTr("简易播放器")
    color: "#141414"

    // ---- 工具函数 ----
    function formatTime(ms) {
        ms = Math.floor(ms / 1000)
        var s = ms % 60
        var m = Math.floor(ms / 60)
        var h = Math.floor(m / 60)
        m = m % 60
        function pad(n) { return (n < 10 ? "0" : "") + n }
        return (h > 0 ? h + ":" + pad(m) : m) + ":" + pad(s)
    }

    function loadFile(url) {
        player.source = url
        player.play()
    }

    // 双击关联文件启动时，startupFile 由 C++ 注入（file:// URL）；正常启动为空
    Component.onCompleted: {
        if (startupFile && startupFile.length > 0)
            loadFile(startupFile)
    }

    // 程序已在运行时再次双击文件：C++ 通过 invokeMethod 调用这里
    function openFileFromShell(url) {
        if (url && url.length > 0)
            loadFile(url)
        window.requestActivate()
    }

    // ---- 播放器内核 ----
    MediaPlayer {
        id: player
        autoPlay: true
        onDurationChanged: seekSlider.to = duration
        onPositionChanged: {
            if (!seekSlider.pressed)
                seekSlider.value = position
        }
    }

    // ---- 视频画面 ----
    VideoOutput {
        id: videoOutput
        anchors.fill: parent
        anchors.bottomMargin: controlBar.height
        source: player
    }

    // ---- 拖拽文件到窗口直接播放 ----
    DropArea {
        anchors.fill: videoOutput
        onDropped: {
            if (drop.urls.length > 0)
                loadFile(drop.urls[0])
        }
    }

    // ---- 底部控制栏 ----
    Rectangle {
        id: controlBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 56
        color: "#202020"

        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 10

            Button {
                text: "打开"
                onClicked: fileDialog.open()
            }

            Button {
                text: player.playbackState === MediaPlayer.PlayingState ? "暂停" : "播放"
                enabled: player.source !== ""
                onClicked: {
                    if (player.playbackState === MediaPlayer.PlayingState)
                        player.pause()
                    else
                        player.play()
                }
            }

            Button {
                text: "停止"
                onClicked: player.stop()
            }

            Text {
                text: formatTime(player.position)
                color: "#cccccc"
                font.pixelSize: 12
            }

            Slider {
                id: seekSlider
                Layout.fillWidth: true
                from: 0
                to: player.duration > 0 ? player.duration : 1
                value: player.position
                onMoved: player.seek(value)
            }

            Text {
                text: formatTime(player.duration)
                color: "#cccccc"
                font.pixelSize: 12
            }

            Slider {
                id: volumeSlider
                Layout.preferredWidth: 100
                from: 0.0
                to: 1.0
                value: player.volume
                onMoved: player.volume = value
            }
        }
    }

    // ---- 打开文件对话框 ----
    FileDialog {
        id: fileDialog
        title: "打开视频文件"
        nameFilters: [
            "视频文件 (*.mp4 *.mkv *.avi *.mov *.wmv *.flv *.m4v *.webm)",
            "所有文件 (*.*)"
        ]
        onAccepted: loadFile(fileDialog.fileUrl)
    }
}
