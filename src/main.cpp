#include <QFileInfo>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QStringList>
#include <QUrl>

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

    QGuiApplication app(argc, argv);

    QQmlApplicationEngine engine;

    // 暴露给 QML：双击打开的文件（file:// URL），没有则为空字符串
    const QString startupFile = startupFileFromArgs();
    engine.rootContext()->setContextProperty(
        QStringLiteral("startupFile"),
        startupFile.isEmpty() ? QString() : QUrl::fromLocalFile(startupFile).toString());

    const QUrl url(QStringLiteral("qrc:/qml/Main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated,
                     &app, [url](QObject *obj, const QUrl &objUrl) {
                         if (!obj && url == objUrl)
                             QCoreApplication::exit(-1);
                     }, Qt::QueuedConnection);
    engine.load(url);

    return app.exec();
}
