// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// One stroke through a context pie that a finger's hold on the Table opened
// (artbook rules 2.17 and 2.18): hold, slide and lift chooses. The pie is
// another process's (tick-tock-context-pies), and the touch stays with the
// Table's window for as long as the finger is down, so the Table passes on what
// it does. The calls, on org.ticktock.ContextPies /ContextPies, in the whole
// desktop's logical coordinates:
//   ExpectStroke(s path, i x, i y): the pie this caller asks for next
//     (ShowLauncherActions, ShowFileActionsAround) is summoned by a press at
//     (x, y) that is still down; `path` names the stroke.
//   Stroke(s path, i x, i y, b moved, b released): as the Qt bridge sends it.
//     Let go without having `moved`, the pie stays open.
//   CancelStroke(s path, b close): it ends and chooses nothing; the pie stays
//     open, or goes with `close`.
// They need no answer. A context pies without ExpectStroke opens the pie as
// clicked: it stays open when the finger lifts, and a tap chooses.

#pragma once

#include <QObject>
#include <QPoint>
#include <QPointF>
#include <QVariantList>
#include <qqmlregistration.h>

class ContextStroke : public QObject
{
    Q_OBJECT
    QML_ELEMENT

public:
    using QObject::QObject;

    /// A finger still down at `global` opens the next pie asked for.
    Q_INVOKABLE void begin(const QPointF &global);
    Q_INVOKABLE void move(const QPointF &global);
    Q_INVOKABLE void release(const QPointF &global, bool moved);
    Q_INVOKABLE void cancel(bool close);

private:
    void send(const QString &method, const QVariantList &arguments) const;
    QString m_path; ///< The stroke going on, or empty.
    QPoint m_at; ///< Where it was last said to be.
};
