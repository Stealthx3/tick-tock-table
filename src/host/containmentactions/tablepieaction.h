// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table pie as a Plasma containment action (org.ticktock.tablepie): the
// shell package's right-button action for desktops (its `defaults`). On a
// desktop whose layout is Plasma's own (Desktop or Folder View, chosen in the
// Table's settings), it puts the Table pie's input and pie over Plasma's
// containment (PlasmaDesktopPie.qml in the Table's package), without changing
// or copying Plasma's containment. On the Table itself it does nothing: the
// Table takes its input itself.
//
// Why a containment action: it is Plasma's own, public extension point for
// what a press on the desktop does (libplasma's ContainmentActions, the same
// as its standard menu and Paste), chosen per desktop in the shell package's
// defaults and shown on the desktop's Mouse Actions page. Plasma loads it for
// every desktop containment it makes, the one a layout switch makes included,
// and its interface has been stable since Plasma 4.

#pragma once

#include <Plasma/ContainmentActions>

#include <QPointer>
#include <QTimer>

class QQuickItem;

class TablePieAction : public Plasma::ContainmentActions
{
    Q_OBJECT

public:
    TablePieAction(QObject *parent, const QVariantList &args);
    ~TablePieAction() override;

    void restore(const KConfigGroup &config) override;
    QList<QAction *> contextualActions() override;

    /// Plasma's own desktop menu (its standard menu, org.kde.contextmenu, with
    /// the containment's own actions, such as the folder view's), at (x, y)
    /// in the containment's item. False when it has no item or no actions.
    Q_INVOKABLE bool showPlasmaMenu(qreal x, qreal y);

private:
    /// Puts PlasmaDesktopPie.qml over the containment once its item exists.
    void ensureOverlay();
    void triggered();
    bool onTable() const;

    QAction *m_action = nullptr;
    QPointer<QQuickItem> m_overlay;
    QTimer m_retry;
    int m_tries = 0;
    Plasma::ContainmentActions *m_plasmaMenu = nullptr;
};
