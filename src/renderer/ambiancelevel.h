// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's ambiance volume for QML (artbook rule 1.18); the rule is in the
// core (ambiance.h), this is glue only.

#pragma once

#include <QObject>
#include <QVariantMap>
#include <qqmlregistration.h>

class AmbianceLevel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// Keys of `state` (all optional), the fields of
    /// ticktock::table::AmbianceState: hasSound, soundOn, fullscreen,
    /// doNotDisturb, mediaPlaying (booleans) and themeVolume, ambianceVolume,
    /// allSounds (numbers, 0 to 1). Returns {volume, reason, fadeOutMs,
    /// fadeInMs}: the fades are how long the player takes to go quieter or louder.
    Q_INVOKABLE QVariantMap level(const QVariantMap &state) const;

    /// The amplitude for a heard level (ticktock::table::amplitude): what the
    /// player sets on its audio output.
    Q_INVOKABLE double amplitude(double heard) const;
};
