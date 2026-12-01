// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Keeps a window alive through a Qt Quick bug: Qt 6.11 and 6.12 take a
// context-menu event at exactly (0, 0) for a keyboard one and map the
// window's active focus item, which can be null
// (QQuickDeliveryAgentPrivate::contextMenuTargets; fixed on Qt's dev branch,
// where the event's reason decides). A right-press on the
// screen's top-left pixel then crashed plasmashell (2026-11-30, Dell core,
// SIGSEGV in QQuickItem::mapToScene). The Table opens its pies from the press
// itself, never from context-menu events, so the guard swallows exactly the
// events that would crash: a null position with no active focus item.

#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <qqmlregistration.h>

class ContextMenuGuard : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    /// The window to guard (in QML: `Window.window` of an item in it).
    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)

public:
    using QObject::QObject;

    QQuickWindow *window() const;
    void setWindow(QQuickWindow *window);

Q_SIGNALS:
    void windowChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    QPointer<QQuickWindow> m_window;
};
