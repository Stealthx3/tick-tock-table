// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Keeps input from the widget overlay's widgets while it closes (rule 5.7).
// `enabled: false` on them does that too, but KDE's theming then gives every
// widget its disabled colors first, about 0.2 s before anything moves, and
// they turn gray as they go. So this stands over them instead, up only while
// the overlay closes: an invisible item that takes the hover and the keyboard
// focus, and an event filter on the window that stops presses, touches, the
// wheel, keys, shortcuts and drops. An item alone would not be enough: a
// widget's shortcuts and drop areas work under it, and Tab walks on from it.
//
// A screen reader presses buttons without any event. Qt's buttons refuse
// that only when disabled, so where accessibility is in use, `disables` is
// true while the shield is up, and the overlay disables its widgets as well.
// KDE's tool buttons answer it in a handler of their own, disabled or not:
// there the shield also blocks the signals of the items' Accessible attached
// objects, which such handlers listen to.

#pragma once

#include <QList>
#include <QPointer>
#include <QQuickItem>
#include <qqmlregistration.h>

class OverlayShield : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    /// The item holding the widgets, a sibling below this one.
    Q_PROPERTY(QQuickItem *covered MEMBER m_covered NOTIFY coveredChanged)
    /// The covered item is to be disabled too (accessibility is in use).
    Q_PROPERTY(bool disables READ disables NOTIFY disablesChanged)

public:
    explicit OverlayShield(QQuickItem *parent = nullptr);

    bool disables() const;

    /// Lets go of what the widgets hold pressed, takes the keyboard focus, and
    /// keeps input from them until lower().
    Q_INVOKABLE void raise();
    /// Gone again: the focus goes back to where it was.
    Q_INVOKABLE void lower();

Q_SIGNALS:
    void coveredChanged();
    void disablesChanged();
    /// Down again, having kept this many presses, keys and the like.
    void lowered(int kept);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void setDisables(bool on);
    void silence(QQuickItem *item);

    QPointer<QQuickItem> m_covered;
    QPointer<QQuickItem> m_focusBefore;
    QPointer<QQuickWindow> m_window;
    QList<QPointer<QObject>> m_silenced;
    int m_kept = 0;
    bool m_disables = false;
};
