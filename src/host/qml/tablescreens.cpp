// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablescreens.h"

#include <QVariantMap>

#include <Plasma/Applet>
#include <Plasma/Containment>
#include <Plasma/Corona>

#include <QDebug>
#include <QGuiApplication>
#include <QScreen>

#include <map>
#include <memory>

namespace
{

/// The screen name of a Corona screen id. The Corona numbers screens itself;
/// its geometry for the id matches one QScreen (mirrored outputs are one
/// screen to plasmashell, so geometries do not repeat).
QString screenName(const Plasma::Corona *corona, int screen)
{
    const QRect geometry = corona->screenGeometry(screen);
    const auto screens = QGuiApplication::screens();
    for (const QScreen *s : screens) {
        if (s->geometry() == geometry) {
            return s->name();
        }
    }
    return QString();
}

/// The other screens' desktop containments in the applet's activity, by
/// Corona screen id.
std::map<int, Plasma::Containment *> otherTables(const Plasma::Applet *applet)
{
    std::map<int, Plasma::Containment *> out;
    Plasma::Containment *own = applet ? applet->containment() : nullptr;
    Plasma::Corona *corona = own ? own->corona() : nullptr;
    if (!corona) {
        return out;
    }
    const auto containments = corona->containments();
    for (Plasma::Containment *c : containments) {
        if (c != own && c->containmentType() == Plasma::Containment::Type::Desktop && int(c->screen()) >= 0 && c->screen() != own->screen()
            && c->activity() == own->activity()) {
            out.emplace(c->screen(), c);
        }
    }
    return out;
}

// Containment::addApplet takes the applet as a raw pointer up to Plasma 6.6
// and as a std::unique_ptr from 6.7 on (it releases it and takes the applet
// over from its old containment either way).
template<typename C>
auto addApplet(C *containment, Plasma::Applet *applet, const QRectF &hint, int) -> decltype(containment->addApplet(std::unique_ptr<Plasma::Applet>(), hint))
{
    return containment->addApplet(std::unique_ptr<Plasma::Applet>(applet), hint);
}
template<typename C>
void addApplet(C *containment, Plasma::Applet *applet, const QRectF &hint, long)
{
    containment->addApplet(applet, hint);
}

} // namespace

QVariantList TableScreens::widgets(QObject *object) const
{
    QVariantList out;
    const auto *containment = qobject_cast<Plasma::Containment *>(object);
    if (!containment) {
        return out;
    }
    for (Plasma::Applet *applet : containment->applets()) {
        // Not the Table's own overlay applet, which is part of the Table.
        if (applet && !applet->destroyed() && applet->pluginMetaData().pluginId() != QLatin1String("org.ticktock.table.overlay")) {
            out.append(QVariantMap{{QStringLiteral("id"), QString::number(applet->id())}, {QStringLiteral("name"), applet->title()}});
        }
    }
    return out;
}

QStringList TableScreens::otherScreens(QObject *object) const
{
    const auto *applet = qobject_cast<Plasma::Applet *>(object);
    QStringList names;
    for (const auto &[screen, containment] : otherTables(applet)) {
        const QString name = screenName(containment->corona(), screen);
        if (!name.isEmpty()) {
            names << name;
        }
    }
    return names;
}

bool TableScreens::moveToScreen(QObject *object, const QString &name) const
{
    auto *applet = qobject_cast<Plasma::Applet *>(object);
    for (const auto &[screen, containment] : otherTables(applet)) {
        if (screenName(containment->corona(), screen) == name) {
            // An invalid hint lets the target Table's layout find a free place.
            addApplet(containment, applet, QRectF(-1, -1, -1, -1), 0);
            return applet->containment() == containment;
        }
    }
    qWarning() << "tick-tock-table: no Table on screen" << name;
    return false;
}

#include "moc_tablescreens.cpp"
