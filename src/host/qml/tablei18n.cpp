// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablei18n.h"

#include <KLazyLocalizedString>
#include <KLocalizedString>

#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

namespace
{
constexpr const char *Domain = "tick-tock-table";

// Every fixed label and description of the Table and widget pies
// (src/core/tablepie.cpp), marked for extraction (Messages.sh).
const KLazyLocalizedString Known[] = {
    kli18nc("Table pie: its hub", "The Table"),
    kli18nc("Table pie slice", "Widgets"),
    kli18nc("Table pie slice", "Edit widgets"),
    kli18nc("Table pie slice", "Paste"),
    kli18nc("Table pie slice", "New"),
    kli18nc("Table pie slice", "Screens"),
    kli18nc("Table pie slice", "Desktops"),
    kli18nc("Table pie slice", "Settings"),
    kli18nc("Table pie slice", "Wallpaper"),
    kli18nc("Widgets submenu", "Add widget…"),
    kli18nc("Widgets submenu", "Manage widgets"),
    kli18nc("Widgets submenu", "Remove"),
    kli18nc("New submenu", "Folder"),
    kli18nc("New submenu", "File"),
    kli18nc("Screens submenu", "Mirror"),
    kli18nc("Screens submenu", "Extend"),
    kli18nc("Screens submenu", "Arrange"),
    kli18nc("Screens submenu", "Only this"),
    kli18nc("Wallpaper submenu", "Next"),
    kli18nc("Wallpaper submenu", "Choose…"),
    kli18nc("Wallpaper submenu", "Dial"),
    kli18nc("Wallpaper submenu", "Slideshow"),
    kli18nc("Desktops submenu: the desktop in use", "Current"),
    kli18nc("Widget pie slice", "Configure…"),
    kli18nc("Widget pie slice", "Resize"),
    kli18nc("Widget pie slice", "Lock in place"),
    kli18nc("Widget pie slice", "Other screen"),
    kli18nc("Widget pie slice", "Add widget"),
    kli18nc("Widget pie slice", "Widget actions"),
    kli18nc("Widget pie slice", "Overlay only"),
    kli18nc("Widget pie: a widget with no name", "Widget"),
    // On Plasma's own desktop (the Table's layout set to Plasma's Desktop or
    // Folder View).
    kli18nc("Settings submenu, on Plasma's own desktop", "Desktop settings…"),
    kli18nc("Settings submenu, on Plasma's own desktop", "Plasma's menu"),
    kli18nc("Why a slice is dimmed on Plasma's own desktop", "Only on the Table"),
};

const QHash<QString, KLazyLocalizedString> &known()
{
    static const QHash<QString, KLazyLocalizedString> map = [] {
        QHash<QString, KLazyLocalizedString> m;
        for (const KLazyLocalizedString &k : Known) {
            m.insert(QString::fromUtf8(k.untranslatedText()), k);
        }
        return m;
    }();
    return map;
}

void translate(QJsonObject &item, const QString &key)
{
    const auto it = known().constFind(item.value(key).toString());
    if (it != known().cend()) {
        item.insert(key, KLocalizedString(*it).toString(Domain));
    }
}

void translateItem(QJsonObject &item)
{
    translate(item, QStringLiteral("label"));
    translate(item, QStringLiteral("description"));
    if (item.contains(QStringLiteral("items"))) {
        QJsonArray items = item.value(QStringLiteral("items")).toArray();
        for (qsizetype i = 0; i < items.size(); ++i) {
            QJsonObject child = items.at(i).toObject();
            translateItem(child);
            items.replace(i, child);
        }
        item.insert(QStringLiteral("items"), items);
    }
}
}

QString ticktock::table::host::translateMenuDocument(const QString &json)
{
    QJsonDocument doc = QJsonDocument::fromJson(json.toUtf8());
    if (!doc.isObject()) {
        return json;
    }
    QJsonObject root = doc.object();
    QJsonObject menu = root.value(QStringLiteral("menu")).toObject();
    if (menu.isEmpty()) {
        return json;
    }
    translateItem(menu);
    root.insert(QStringLiteral("menu"), menu);
    return QString::fromUtf8(QJsonDocument(root).toJson(QJsonDocument::Compact));
}

QString TableI18n::menu(const QString &json) const
{
    return ticktock::table::host::translateMenuDocument(json);
}

#include "moc_tablei18n.cpp"
