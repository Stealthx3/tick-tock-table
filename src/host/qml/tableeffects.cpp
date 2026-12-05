// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tableeffects.h"

#include <KWindowEffects>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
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

void TableEffects::keepTimepieceAbove(const QUrl &script)
{
    if (m_keeping || !script.isLocalFile()) {
        return;
    }
    m_keeping = true;
    const QString name = QStringLiteral("ticktock-table-timepiece-above");
    const auto call = [](const char *method, const QVariantList &args) {
        auto message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Scripting"),
                                                      QStringLiteral("org.kde.kwin.Scripting"), QLatin1String(method));
        message.setArguments(args);
        QDBusConnection::sessionBus().asyncCall(message);
    };
    // In order on one connection. A script left by an earlier plasmashell goes first.
    call("unloadScript", {name});
    call("loadScript", {script.toLocalFile(), name});
    call("start", {});
}

#include "moc_tableeffects.cpp"
