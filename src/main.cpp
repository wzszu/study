#include <QFileInfo>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QStringList>
#include <QUrl>
#include <QVariant>

#include <functional>

#include "singleinstance.h"

#ifdef Q_OS_MACOS
#include <QEvent>
#include <QFileOpenEvent>

// macOS 上「双击文件」不是命令行参数：LaunchServices 会把文件投递成
// QFileOpenEvent 事件（程序已运行时也一样，不会再起第二个进程）。
// 所以这里子类化 QGuiApplication 拦截该事件，再转交给同一个处理流程。
class Application : public QGuiApplication
{
public:
    using QGuiApplication::QGuiApplication;

    std::function<void(const QString &)> fileOpenHandler;

protected:
    bool event(QEvent *e) override
    {
        if (e->type() == QEvent::FileOpen) {
            const auto *openEvent = static_cast<QFileOpenEvent *>(e);
            if (fileOpenHandler)
                fileOpenHandler(openEvent->file());
            return true;
        }
        return QGuiApplication::event(e);
    }
};
#endif

// 从命令行参数里取第一个真实存在的文件路径。
// 双击关联文件时，Windows 会用 `StudyPlayer.exe "C:\path\to\video.mp4"` 启动本程序，
// 这个路径就是 argv[1]（用 QCoreApplication::arguments() 取，能正确处理中文路径）。
static QString startupFileFromArgs()
{
    const QStringList args = QCoreApplication::arguments();
    for (int i = 1; i < args.size(); ++i) {
        const QString &arg = args.at(i);
        if (arg.startsWith(QLatin1Char('-')))   // 跳过 -style、-platform 之类的 Qt 参数
            continue;
        if (QFileInfo::exists(arg))
            return arg;
    }
    return QString();
}

int main(int argc, char *argv[])
{
#ifdef Q_OS_WIN
    // 默认用 Windows Media Foundation 后端，比 DirectShow 对常见 H.264 视频支持更好
    qputenv("QT_MULTIMEDIA_PREFERRED_PLUGINS", "windowsmediafoundation");
#endif

#if QT_VERSION < QT_VERSION_CHECK(6, 0, 0)
    QCoreApplication::setAttribute(Qt::AA_EnableHighDpiScaling);
#endif

    // QML FileDialog 内部的 Settings 依赖这三个标识，不设置会报错
    QCoreApplication::setOrganizationName("wzszu");
    QCoreApplication::setOrganizationDomain("wzszu.github.io");
    QCoreApplication::setApplicationName("StudyPlayer");

#ifdef Q_OS_MACOS
    Application app(argc, argv);
#else
    QGuiApplication app(argc, argv);
#endif

    const QString startupFile = startupFileFromArgs();

    // ---- 单实例：已有主实例时，把文件路径转交给它并退出 ----
    SingleInstance instance;
    if (!instance.isPrimary()) {
        instance.notifyPrimary(startupFile);   // 路径可为空，表示只是再次启动
        return 0;
    }

    QQmlApplicationEngine engine;

    // 首次启动（主实例自己的命令行参数）通过上下文属性交给 QML
    engine.rootContext()->setContextProperty(
        QStringLiteral("startupFile"),
        startupFile.isEmpty() ? QString() : QUrl::fromLocalFile(startupFile).toString());

    // 把文件路径投给已加载的 QML：返回 false 表示界面还没起来
    auto deliverToQml = [&engine](const QString &path) -> bool {
        if (engine.rootObjects().isEmpty())
            return false;
        QMetaObject::invokeMethod(engine.rootObjects().constFirst(),
                                  "openFileFromShell",
                                  Q_ARG(QVariant, QUrl::fromLocalFile(path).toString()));
        return true;
    };

    // 二次启动发来的路径：界面已就绪就直接播放，否则先缓存（对应 Studio 里 delay_open_files_ 的思路）
    QString pendingFile;
    bool hasPendingFile = false;

    QObject::connect(&instance, &SingleInstance::fileRequested, &app,
                     [&pendingFile, &hasPendingFile, &deliverToQml](const QString &path) {
                         if (!deliverToQml(path)) {
                             pendingFile = path;
                             hasPendingFile = true;
                         }
                     });

#ifdef Q_OS_MACOS
    // 双击文件 / open -a StudyPlayer.app xxx.mp4：LaunchServices 投递 QFileOpenEvent
    app.fileOpenHandler = [&pendingFile, &hasPendingFile, &deliverToQml](const QString &path) {
        if (!deliverToQml(path)) {
            pendingFile = path;
            hasPendingFile = true;
        }
    };
#endif

    const QUrl url(QStringLiteral("qrc:/qml/Main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated, &app,
                     [url, &pendingFile, &hasPendingFile, &deliverToQml](QObject *obj,
                                                                        const QUrl &objUrl) {
                         if (!obj && url == objUrl) {
                             QCoreApplication::exit(-1);
                             return;
                         }
                         if (obj && objUrl == url && hasPendingFile) {
                             deliverToQml(pendingFile);
                             hasPendingFile = false;
                         }
                     },
                     Qt::QueuedConnection);
    engine.load(url);

    return app.exec();
}
