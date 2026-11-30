// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tableeffects.h"

#include <KWindowEffects>

#include <QWindow>

bool TableEffects::blurAvailable() const
{
    return KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
}

void TableEffects::blurBehind(QObject *window, bool on) const
{
    if (auto *w = qobject_cast<QWindow *>(window)) {
        KWindowEffects::enableBlurBehind(w, on);
    }
}

#include "moc_tableeffects.cpp"
