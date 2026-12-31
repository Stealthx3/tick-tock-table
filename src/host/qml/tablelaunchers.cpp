// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablelaunchers.h"

#include "tablelog.h"

#include "overlayrouter.h"

#include <KService>

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDebug>
#include <QJSEngine>
#include <QVariant>

using namespace Qt::StringLiterals;

namespace
{
const QString ContextPies = u"org.ticktock.ContextPies"_s;

QString appId(const QString &app)
{
    QString id = app.trimmed();
    if (id.endsWith(u".desktop"_s)) {
        id.chop(8);
    }
    return id;
}
}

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

bool TableLaunchers::anyOther(QObject *self, const QString &method) const
{
    const QByteArray name = method.toUtf8();
    for (const QPointer<QObject> &t : m_tables) {
        if (!t || t == self) {
            continue;
        }
        QVariant answer;
        if (QMetaObject::invokeMethod(t, name.constData(), Q_RETURN_ARG(QVariant, answer)) && answer.toBool()) {
            return true;
        }
    }
    return false;
}

QString TableLaunchers::desktopFile(const QString &app) const
{
    const QString id = appId(app);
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
        qCInfo(lcTable) << "tick-tock-table: AddLauncher: no app" << app;
        return false;
    }
    // The Table on the screen in use, else the first, of the activity in
    // use: another activity's Tables stay loaded once shown.
    const QString screen = OverlayRouter::instance()->screenInUse();
    QObject *target = nullptr;
    for (const QPointer<QObject> &t : std::as_const(m_tables)) {
        if (!t || !t->property("onCurrentActivity").toBool()) {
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
    QMetaObject::invokeMethod(target, "addLauncher", Q_RETURN_ARG(QVariant, added), Q_ARG(QVariant, path), Q_ARG(QVariant, appId(app)));
    return added.toBool();
}

bool TableLaunchers::askClicked(const char *method, const QString &app)
{
    QVariant answer;
    return m_clicked && QMetaObject::invokeMethod(m_clicked, method, Q_RETURN_ARG(QVariant, answer), Q_ARG(QVariant, appId(app))) && answer.toBool();
}

bool TableLaunchers::CanRemoveLauncher(const QString &app)
{
    return askClicked("canRemoveLauncher", app);
}

bool TableLaunchers::RemoveLauncher(const QString &app)
{
    if (askClicked("removeLauncher", app)) {
        return true;
    }
    qCInfo(lcTable) << "tick-tock-table: RemoveLauncher: nothing removed for" << app;
    return false;
}

bool TableLaunchers::ShowWidgetPie(const QString &app)
{
    for (const QPointer<QObject> &t : std::as_const(m_tables)) {
        QVariant shown;
        if (t && QMetaObject::invokeMethod(t, "showLauncherWidgetPie", Q_RETURN_ARG(QVariant, shown), Q_ARG(QVariant, appId(app))) && shown.toBool()) {
            return true;
        }
    }
    qCInfo(lcTable) << "tick-tock-table: ShowWidgetPie: no right-clicked launcher for" << app;
    return false;
}

bool TableLaunchers::ShowTablePieAt(int x, int y)
{
    // Each Table answers for its own output only, so at most one opens.
    for (const QPointer<QObject> &t : std::as_const(m_tables)) {
        QVariant shown;
        if (t && QMetaObject::invokeMethod(t, "showTablePieAt", Q_RETURN_ARG(QVariant, shown), Q_ARG(QVariant, x), Q_ARG(QVariant, y))
            && shown.toBool()) {
            return true;
        }
    }
    qCInfo(lcTable) << "tick-tock-table: ShowTablePieAt" << x << y << ": no Table open to it there";
    return false;
}

bool TableLaunchers::showAppPie(QObject *table, const QString &app, const QPointF &globalPos)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.interface() || !bus.interface()->isServiceRegistered(ContextPies)) {
        return false;
    }
    m_clicked = table;
    callAppPie(u"ShowLauncherActions"_s, appId(app), globalPos.toPoint());
    return true;
}

void TableLaunchers::callAppPie(const QString &method, const QString &app, const QPoint &at)
{
    QDBusMessage call = QDBusMessage::createMethodCall(ContextPies, u"/ContextPies"_s, ContextPies, method);
    call << app << at.x() << at.y();
    // As TableCard: no answer in 5 s is a failed pie, not a 25 s wait.
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 5000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, method, app, at](QDBusPendingCallWatcher *w) {
        const QDBusPendingReply<bool> reply = *w;
        w->deleteLater();
        if (reply.isError() && reply.error().type() == QDBusError::UnknownMethod && method == u"ShowLauncherActions"_s) {
            // A context pies without the widget-pie slice.
            callAppPie(u"ShowAppActions"_s, app, at);
        } else if (reply.isError()) {
            Q_EMIT appPieShown(false, reply.error().message());
        } else {
            Q_EMIT appPieShown(reply.value(), method);
        }
    });
}

#include "moc_tablelaunchers.cpp"
