#include "singleinstance.h"

#include <QCryptographicHash>
#include <QLocalServer>
#include <QLocalSocket>
#include <QSharedMemory>

namespace {

// 共享内存键 / 套接字名：应用名 + 用户名哈希。
// 加用户名是为了多用户登录同一台机器时互不干扰；哈希只是为了得到一个合法且短的名称。
QString instanceKey()
{
    const QString raw = QStringLiteral("StudyPlayer-single-instance-%1")
                            .arg(QString::fromLocal8Bit(qgetenv("USERNAME")));
    return QString::fromLatin1(
        QCryptographicHash::hash(raw.toUtf8(), QCryptographicHash::Sha1).toHex());
}

// 探测主实例是否真的活着（上次崩溃可能留下共享内存残段，但没人监听套接字）
bool probePrimary(const QString &key)
{
    QLocalSocket socket;
    socket.connectToServer(key);
    if (!socket.waitForConnected(300))
        return false;
    socket.disconnectFromServer();
    return true;
}

} // namespace

SingleInstance::SingleInstance(QObject *parent)
    : QObject(parent)
    , m_key(instanceKey())
{
    m_sharedMemory = new QSharedMemory(m_key, this);

    bool created = m_sharedMemory->create(1);
    if (!created) {
        // 已经有人占着这个键：可能是真实例，也可能是上次异常退出的残留
        if (!probePrimary(m_key)) {
            m_sharedMemory->attach();   // 先挂上再 detach，才能清除残留段
            m_sharedMemory->detach();
            created = m_sharedMemory->create(1);
        }
    }

    m_primary = created;
    if (m_primary)
        startServer();
}

SingleInstance::~SingleInstance()
{
    if (m_server) {
        m_server->close();
        QLocalServer::removeServer(m_key);
    }
    if (m_sharedMemory && m_sharedMemory->isAttached())
        m_sharedMemory->detach();
}

void SingleInstance::startServer()
{
    QLocalServer::removeServer(m_key);   // 清掉可能遗留的套接字文件
    m_server = new QLocalServer(this);
    if (!m_server->listen(m_key))
        return;

    connect(m_server, &QLocalServer::newConnection, this, [this]() {
        while (QLocalSocket *socket = m_server->nextPendingConnection()) {
            connect(socket, &QLocalSocket::readyRead, this, [this, socket]() {
                const QString path = QString::fromUtf8(socket->readAll());
                emit fileRequested(path);
                socket->disconnectFromServer();
            });
            connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
        }
    });
}

bool SingleInstance::notifyPrimary(const QString &filePath)
{
    QLocalSocket socket;
    socket.connectToServer(m_key);
    if (!socket.waitForConnected(1000))
        return false;

    socket.write(filePath.toUtf8());
    socket.flush();
    socket.waitForBytesWritten(1000);
    socket.disconnectFromServer();
    return true;
}
