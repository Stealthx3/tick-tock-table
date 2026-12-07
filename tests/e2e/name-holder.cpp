// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Test helper: owns a session bus name the way tick-tock-pie-engine's
// ActivePie does while a pie is open (replacement allowed), prints "owned",
// then "lost" and exits once another connection takes the name over.
// Usage: table-name-holder org.ticktock.ActivePie

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusServiceWatcher>
#include <cstdio>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (argc < 2) {
        std::fprintf(stderr, "usage: %s NAME\n", argv[0]);
        return 2;
    }
    const QString name = QString::fromLocal8Bit(argv[1]);
    QDBusConnection bus = QDBusConnection::sessionBus();
    const QString me = bus.baseService();
    QDBusServiceWatcher watcher(name, bus, QDBusServiceWatcher::WatchForOwnerChange);
    bool lost = false; // the takeover and the release that follows: one "lost"
    QObject::connect(&watcher, &QDBusServiceWatcher::serviceOwnerChanged, &app, [&](const QString &, const QString &, const QString &owner) {
        if (owner != me && !lost) {
            lost = true;
            std::printf("lost\n");
            std::fflush(stdout);
            app.quit();
        }
    });
    const auto reply = bus.interface()->registerService(name, QDBusConnectionInterface::DontQueueService, QDBusConnectionInterface::AllowReplacement);
    if (!reply.isValid() || reply.value() != QDBusConnectionInterface::ServiceRegistered) {
        std::printf("not owned\n");
        return 1;
    }
    std::printf("owned\n");
    std::fflush(stdout);
    return app.exec();
}
