// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablelaunchers.h"

#include "overlayrouter.h"

#include <KService>

#include <QDBusConnection>
#include <QDebug>
#include <QJSEngine>
#include <QVariant>

using namespace Qt::StringLiterals;

TableLaunchers::TableLaunchers(QObject *parent)
    : QObject(parent)
{
}

TableLaunchers *TableLaunchers::instance()
{
    static TableLaunchers *launchers = [] {
        auto *l = new TableLaunchers;
        if (!QDBusConnection::sessionBus().registerObject(u"/org/ticktock/Table"_s, l, QDBusConnection::ExportScriptableSlots)) {
            qWarning() << "tick-tock-table: the Table's D-Bus entry could not be registered";
        }
        return l;
    }();
    return launchers;
}

TableLaunchers *TableLaunchers::create(QQmlEngine *, QJSEngine *)
{
    TableLaunchers *l = instance();
    QJSEngine::setObjectOwnership(l, QJSEngine::CppOwnership); // shared by every screen's engine
    return l;
}

void TableLaunchers::add(QObject *table)
{
    if (table && !m_tables.contains(table)) {
        m_tables.append(table);
    }
}

void TableLaunchers::remove(QObject *table)
{
    m_tables.removeAll(table);
}

QString TableLaunchers::desktopFile(const QString &app) const
{
    QString id = app.trimmed();
    if (id.endsWith(u".desktop"_s)) {
        id.chop(8);
    }
    if (id.isEmpty()) {
        return QString();
    }
    const KService::Ptr service = KService::serviceByDesktopName(id);
    return service && service->isApplication() ? service->entryPath() : QString();
}

bool TableLaunchers::AddLauncher(const QString &app)
{
    const QString path = desktopFile(app);
    if (path.isEmpty()) {
        qInfo() << "tick-tock-table: AddLauncher: no app" << app;
        return false;
    }
    // The Table on the screen in use, else the first.
    const QString screen = OverlayRouter::instance()->screenInUse();
    QObject *target = nullptr;
    for (const QPointer<QObject> &t : std::as_const(m_tables)) {
        if (!t) {
            continue;
        }
        if (!target) {
            target = t;
        }
        if (t->property("outputName").toString() == screen) {
            target = t;
            break;
        }
    }
    if (!target) {
        return false;
    }
    QVariant added;
    QString id = app.trimmed();
    if (id.endsWith(u".desktop"_s)) {
        id.chop(8);
    }
    QMetaObject::invokeMethod(target, "addLauncher", Q_RETURN_ARG(QVariant, added), Q_ARG(QVariant, path), Q_ARG(QVariant, id));
    return added.toBool();
}

#include "moc_tablelaunchers.cpp"
