// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// KWin's effects for the Table's windows: the widget overlay's backdrop blur
// (case study p. 59, "KWin's blur effect"; rule 5.2's dimmed windows). Asked
// through KWindowSystem, which KWin answers when its blur effect is on.

#pragma once

#include <QObject>
#include <QUrl>
#include <qqmlregistration.h>

class TableEffects : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// KWin's blur effect is there to ask.
    Q_INVOKABLE bool blurAvailable() const;

    /// Blurs what is behind `window` (a QWindow), all of it, or stops.
    Q_INVOKABLE void blurBehind(QObject *window, bool on) const;

    /// Loads the KWin script at `script` (a file URL) that keeps The Timepiece
    /// above the Table's full-screen surfaces. Once per process.
    Q_INVOKABLE void keepTimepieceAbove(const QUrl &script);

private:
    bool m_keeping = false;
};
