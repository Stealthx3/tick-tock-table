// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ambiancelevel.h"

#include <ambiance.h>

QVariantMap AmbianceLevel::level(const QVariantMap &state) const
{
    ticktock::table::AmbianceState s;
    s.hasSound = state.value(QStringLiteral("hasSound"), s.hasSound).toBool();
    s.soundOn = state.value(QStringLiteral("soundOn"), s.soundOn).toBool();
    s.fullscreen = state.value(QStringLiteral("fullscreen"), s.fullscreen).toBool();
    s.doNotDisturb = state.value(QStringLiteral("doNotDisturb"), s.doNotDisturb).toBool();
    s.mediaPlaying = state.value(QStringLiteral("mediaPlaying"), s.mediaPlaying).toBool();
    s.themeVolume = state.value(QStringLiteral("themeVolume"), s.themeVolume).toDouble();
    s.ambianceVolume = state.value(QStringLiteral("ambianceVolume"), s.ambianceVolume).toDouble();
    s.allSounds = state.value(QStringLiteral("allSounds"), s.allSounds).toDouble();
    const ticktock::table::AmbianceLevel l = ticktock::table::ambianceLevel(s);
    return {{QStringLiteral("volume"), l.volume},
            {QStringLiteral("reason"), QString::fromStdString(l.reason)},
            {QStringLiteral("fadeOutMs"), ticktock::table::AmbianceFadeOutMs},
            {QStringLiteral("fadeInMs"), ticktock::table::AmbianceFadeInMs}};
}

double AmbianceLevel::amplitude(double heard) const
{
    return ticktock::table::amplitude(heard);
}
