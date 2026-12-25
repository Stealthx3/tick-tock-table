// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's animation speed, read from Plasma's global speed first: the
// all-effects factor is kdeglobals [KDE] AnimationDurationFactor when set,
// else the old ticktockrc [Animation] AllEffects while [Animation]
// MovedToPlasma is not true, else 1 (animationspeed.h has the rule). Never
// writes either file. Follows both files live.

#pragma once

#include <QObject>
#include <QString>

#include <KConfigWatcher>
#include <KSharedConfig>

class PlasmaSpeed : public QObject
{
    Q_OBJECT
public:
    /// `ticktockrc` and `kdeglobals` by default; the names are for tests.
    explicit PlasmaSpeed(const QString &ticktockrc = QStringLiteral("ticktockrc"), const QString &kdeglobals = QStringLiteral("kdeglobals"), QObject *parent = nullptr);

    /// The all-effects factor, read afresh.
    double allEffects() const;
    /// The factor for the effect with this [Table] speed key, read afresh.
    double speedFactor(const QString &key) const;

    /// Rereads both files from disk, for a change whose notification was lost.
    void reparse();

Q_SIGNALS:
    /// kdeglobals [KDE] changed (Plasma's own speed). A change of ticktockrc
    /// ([Animation] AllEffects or MovedToPlasma, [Table]) is the owner's to
    /// watch: TableSettings already does.
    void changed();

private:
    KSharedConfig::Ptr m_ticktock;
    KSharedConfig::Ptr m_globals;
    KConfigWatcher::Ptr m_globalsWatcher;
};
