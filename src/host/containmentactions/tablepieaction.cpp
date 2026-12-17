// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepieaction.h"

#include <KConfig>
#include <KConfigGroup>
#include <KPluginFactory>
#include <Plasma/Containment>
#include <Plasma/Corona>
#include <Plasma/PluginLoader>
#include <PlasmaQuick/AppletQuickItem>

#include <QAction>
#include <QGuiApplication>
#include <QLoggingCategory>
#include <QMenu>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QWindow>

using namespace Qt::StringLiterals;

Q_LOGGING_CATEGORY(lcTablePie, "org.ticktock.table", QtWarningMsg)

namespace
{
constexpr auto TablePlugin = "org.ticktock.table"_L1;
constexpr auto OverlayFile = "plasma/plasmoids/org.ticktock.table/contents/ui/PlasmaDesktopPie.qml"_L1;
}

TablePieAction::TablePieAction(QObject *parent, const QVariantList &args)
    : Plasma::ContainmentActions(parent, args)
    , m_action(new QAction(this))
{
    m_action->setText(u"Table pie"_s);
    connect(m_action, &QAction::triggered, this, &TablePieAction::triggered);
    m_retry.setInterval(250);
    connect(&m_retry, &QTimer::timeout, this, &TablePieAction::ensureOverlay);
}

TablePieAction::~TablePieAction()
{
    delete m_overlay.data();
}

bool TablePieAction::onTable() const
{
    auto *self = const_cast<TablePieAction *>(this);
    Plasma::Containment *c = self->containment();
    return !c || c->pluginMetaData().pluginId() == TablePlugin;
}

void TablePieAction::restore(const KConfigGroup &config)
{
    Q_UNUSED(config)
    Plasma::Containment *c = containment();
    if (!c || onTable() || c->containmentType() != Plasma::Containment::Type::Desktop) {
        return;
    }
    // The containment's item is made after its actions are restored (at
    // start, and on a layout switch): try until it is there.
    m_tries = 0;
    m_retry.start();
    connect(c, &Plasma::Containment::uiReadyChanged, this, &TablePieAction::ensureOverlay, Qt::UniqueConnection);
}

void TablePieAction::ensureOverlay()
{
    Plasma::Containment *c = containment();
    if (m_overlay || !c || onTable()) {
        m_retry.stop();
        return;
    }
    auto *item = PlasmaQuick::AppletQuickItem::itemForApplet(c);
    QQmlContext *context = item ? qmlContext(item) : nullptr;
    if (!item || !context || !item->window()) {
        if (++m_tries > 120) { // 30 s
            m_retry.stop();
            qCWarning(lcTablePie) << "tick-tock-table: Plasma's desktop" << c->id() << "has no item; no Table pie there";
        }
        return;
    }
    m_retry.stop();
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, OverlayFile);
    if (path.isEmpty()) {
        qCWarning(lcTablePie) << "tick-tock-table: the Table's package is not installed; no Table pie on Plasma's desktop";
        return;
    }
    QQmlComponent component(context->engine(), QUrl::fromLocalFile(path));
    // In the containment's own context, as its package's items are: the
    // translation functions and Plasma's attached types work there.
    QObject *object = component.beginCreate(context);
    auto *overlay = qobject_cast<QQuickItem *>(object);
    if (!overlay) {
        qCWarning(lcTablePie) << "tick-tock-table: the Table pie cannot load on Plasma's desktop:" << component.errorString();
        delete object;
        return;
    }
    overlay->setProperty("containmentItem", QVariant::fromValue(static_cast<QQuickItem *>(item)));
    overlay->setProperty("containment", QVariant::fromValue(static_cast<QObject *>(c)));
    overlay->setProperty("plugin", QVariant::fromValue(static_cast<QObject *>(this)));
    overlay->setParentItem(item);
    overlay->setParent(item);
    component.completeCreate();
    m_overlay = overlay;
    qCInfo(lcTablePie) << "tick-tock-table: the Table pie is over Plasma's desktop" << c->pluginMetaData().pluginId() << "id" << c->id();
}

QList<QAction *> TablePieAction::contextualActions()
{
    // None on the Table: Plasma's containment then leaves the press alone,
    // exactly as with no action bound (the Table takes its input itself).
    if (onTable()) {
        return {};
    }
    // One action: Plasma's containment then triggers it with the press's
    // position as its data instead of showing a menu.
    return {m_action};
}

void TablePieAction::triggered()
{
    if (onTable()) {
        return; // the Table opens its pie itself
    }
    ensureOverlay();
    const QPoint pos = m_action->data().toPoint();
    // Plasma passes the Menu key on as a right-press with no position: no
    // button is down then.
    const bool keyboard = !(QGuiApplication::mouseButtons() & Qt::RightButton);
    if (m_overlay) {
        QMetaObject::invokeMethod(m_overlay, "summonFromAction", Q_ARG(QVariant, pos.x()), Q_ARG(QVariant, pos.y()), Q_ARG(QVariant, keyboard));
        return;
    }
    // No Table pie here (its QML modules are missing): Plasma's own menu, so
    // the desktop never goes without one.
    showPlasmaMenu(pos.x(), pos.y());
}

bool TablePieAction::showPlasmaMenu(qreal x, qreal y)
{
    Plasma::Containment *c = containment();
    auto *item = c ? PlasmaQuick::AppletQuickItem::itemForApplet(c) : nullptr;
    if (!item || !item->window()) {
        return false;
    }
    if (!m_plasmaMenu) {
        m_plasmaMenu = Plasma::PluginLoader::self()->loadContainmentActions(c, u"org.kde.contextmenu"_s);
        if (!m_plasmaMenu) {
            qCWarning(lcTablePie) << "tick-tock-table: Plasma's standard menu (org.kde.contextmenu) is not installed";
            return false;
        }
        m_plasmaMenu->setContainment(c);
    }
    // Its defaults, as Plasma's desktop has them: read from an empty,
    // in-memory configuration.
    static KConfig defaults(QString(), KConfig::SimpleConfig);
    m_plasmaMenu->restore(KConfigGroup(&defaults, u"PlasmaMenu"_s));
    // The containment's own actions (the folder view's Paste, Undo, ...)
    // bring themselves up to date first, as before Plasma's own menu.
    QMetaObject::invokeMethod(item, "prepareContextualActions");
    Q_EMIT c->contextualActionsAboutToShow();

    auto *menu = new QMenu;
    menu->setAttribute(Qt::WA_DeleteOnClose);
    const QList<QAction *> actions = m_plasmaMenu->contextualActions();
    for (QAction *a : actions) {
        if (a) {
            menu->addAction(a);
        }
    }
    if (menu->isEmpty()) {
        delete menu;
        return false;
    }
    menu->winId();
    menu->windowHandle()->setTransientParent(item->window());
    const QPoint global = item->mapToGlobal(QPointF(x, y)).toPoint();
    connect(menu, &QMenu::aboutToHide, menu, [] {
        qCInfo(lcTablePie) << "tick-tock-table: Plasma's menu closed";
    });
    menu->popup(global);
    qCInfo(lcTablePie) << "tick-tock-table: Plasma's menu opened on Plasma's desktop with" << menu->actions().size() << "entries at" << global;
    return true;
}

K_PLUGIN_CLASS_WITH_JSON(TablePieAction, "tablepieaction.json")

#include "tablepieaction.moc"
