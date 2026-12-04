#include <QGuiApplication>
#include <QQmlApplicationEngine>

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
    const QUrl url(QStringLiteral("qrc:/qml/Main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated,
                     &app, [url](QObject *obj, const QUrl &objUrl) {
                         if (!obj && url == objUrl)
                             QCoreApplication::exit(-1);
                     }, Qt::QueuedConnection);
    engine.load(url);

    return app.exec();
}
