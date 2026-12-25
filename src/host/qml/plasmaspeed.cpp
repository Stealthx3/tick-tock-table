// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "plasmaspeed.h"

#include <KConfigGroup>

#include <animationspeed.h>

#include <optional>

PlasmaSpeed::PlasmaSpeed(const QString &ticktockrc, const QString &kdeglobals, QObject *parent)
    : QObject(parent)
    , m_ticktock(KSharedConfig::openConfig(ticktockrc))
    , m_globals(KSharedConfig::openConfig(kdeglobals)) // the full cascade: session overlay and /etc/xdg count
{
    m_globalsWatcher = KConfigWatcher::create(m_globals);
    connect(m_globalsWatcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &) {
        if (group.name() == QLatin1String("KDE")) {
            Q_EMIT changed();
        }
    });
}

void PlasmaSpeed::reparse()
{
    m_ticktock->reparseConfiguration();
    m_globals->reparseConfiguration();
}

double PlasmaSpeed::allEffects() const
{
    const KConfigGroup kde = m_globals->group(QStringLiteral("KDE"));
    std::optional<double> plasma;
    if (kde.hasKey("AnimationDurationFactor")) {
        plasma = kde.readEntry("AnimationDurationFactor", 1.0);
    }
    const KConfigGroup animation = m_ticktock->group(QStringLiteral("Animation"));
    return ticktock::table::allEffectsFactor(plasma, animation.readEntry("MovedToPlasma", false), animation.readEntry("AllEffects", QString()).toStdString());
}

double PlasmaSpeed::speedFactor(const QString &key) const
{
    return ticktock::table::speedFactor(m_ticktock->group(QStringLiteral("Table")).readEntry(key, QString()).toStdString(), allEffects());
}
