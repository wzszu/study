#pragma once

#include <QObject>
#include <QString>

class QLocalServer;
class QSharedMemory;

// 单实例管理（Windows 上双击文件的核心之一）：
//  - 第一个进程创建共享内存成功 → 主实例，同时 listen 一个本地套接字
//  - 后续进程创建失败 → 把文件路径发给主实例，然后自己退出
// 这样「程序已开着时再双击另一个视频」会复用同一个窗口，而不是开第二个进程。
class SingleInstance : public QObject
{
    Q_OBJECT

public:
    explicit SingleInstance(QObject *parent = nullptr);
    ~SingleInstance() override;

    bool isPrimary() const { return m_primary; }

    // 二次实例调用：把文件路径转交主实例（filePath 可为空，表示只是再次启动）
    bool notifyPrimary(const QString &filePath);

signals:
    // 主实例收到二次实例发来的文件路径
    void fileRequested(const QString &filePath);

private:
    void startServer();

    QString m_key;
    bool m_primary = false;
    QSharedMemory *m_sharedMemory = nullptr;
    QLocalServer *m_server = nullptr;
};
