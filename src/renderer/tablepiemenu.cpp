// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepiemenu.h"

#include "formlayouts.h"

#include <tablepie.h>

#include <QDebug>
#include <QStringList>
#include <QVariantList>

namespace
{
/// What the core changed so the engine takes the menu (sanitizeMenu).
void logChanges(const std::vector<std::string> &changes)
{
    for (const std::string &c : changes) {
        qWarning().noquote() << "tick-tock-table: pie menu:" << QString::fromStdString(c);
    }
}
}

namespace
{
std::vector<std::string> strings(const QVariant &value)
{
    std::vector<std::string> out;
    const QStringList list = value.toStringList();
    for (const QString &s : list) {
        out.push_back(s.toStdString());
    }
    return out;
}
}

QString TablePieMenu::document(const QVariantMap &state) const
{
    using namespace Qt::StringLiterals;
    ticktock::table::TableState st;
    st.screenName = state.value(u"screenName"_s).toString().toStdString();
    st.screenCount = state.value(u"screenCount"_s, 1).toInt();
    st.currentDesktop = state.value(u"currentDesktop"_s).toString().toStdString();
    const QVariantList desktops = state.value(u"desktops"_s).toList();
    for (const QVariant &d : desktops) {
        const QVariantMap m = d.toMap();
        st.desktops.push_back({m.value(u"id"_s).toString().toStdString(), m.value(u"name"_s).toString().toStdString()});
    }
    const auto flag = [&state](const char *key) {
        return state.value(QString::fromLatin1(key)).toBool();
    };
    st.widgetsLocked = flag("widgetsLocked");
    const QVariantList widgets = state.value(u"widgets"_s).toList();
    for (const QVariant &w : widgets) {
        const QVariantMap m = w.toMap();
        st.widgets.push_back({m.value(u"id"_s).toString().toStdString(), m.value(u"name"_s).toString().toStdString()});
    }
    st.overlayAvailable = flag("overlayAvailable");
    st.canPaste = flag("canPaste");
    st.canCreateFiles = flag("canCreateFiles");
    st.canChangeScreens = flag("canChangeScreens");
    st.canArrangeScreens = flag("canArrangeScreens");
    st.canCreateDesktop = flag("canCreateDesktop");
    st.slideshow = flag("slideshow");
    st.dialAvailable = flag("dialAvailable");
    st.plasmaDesktop = flag("plasmaDesktop");
    st.screenMode = state.value(u"screenMode"_s).toString().toStdString();
    st.layout = strings(state.value(u"layout"_s));
    std::vector<std::string> changes;
    const std::string json = ticktock::table::withFormLayouts(ticktock::table::tablePieDocument(st, &changes), "table");
    logChanges(changes);
    return QString::fromStdString(json);
}


namespace
{
std::vector<ticktock::table::WidgetOwnAction> ownActions(const QVariantList &actions)
{
    using namespace Qt::StringLiterals;
    std::vector<ticktock::table::WidgetOwnAction> out;
    for (const QVariant &a : actions) {
        const QVariantMap m = a.toMap();
        QString label = m.value(u"label"_s).toString();
        // Qt's accelerator marker: "&&" is a literal "&", a single "&" marks a key.
        label.replace(u"&&"_s, u"\x01"_s).remove(u'&').replace(u"\x01"_s, u"&"_s);
        out.push_back({label.toStdString(),
                       m.value(u"icon"_s).toString().toStdString(),
                       m.value(u"enabled"_s, true).toBool(),
                       m.value(u"name"_s).toString().toStdString()});
    }
    return out;
}
}

QStringList TablePieMenu::ownActionKeys(const QVariantList &actions) const
{
    QStringList keys;
    for (const std::string &k : ticktock::table::ownActionKeys(ownActions(actions))) {
        keys << QString::fromStdString(k);
    }
    return keys;
}

QString TablePieMenu::widgetDocument(const QVariantMap &state) const
{
    using namespace Qt::StringLiterals;
    ticktock::table::WidgetState st;
    st.id = state.value(u"id"_s).toString().toStdString();
    st.name = state.value(u"name"_s).toString().toStdString();
    st.widgetsLocked = state.value(u"widgetsLocked"_s).toBool();
    st.locked = state.value(u"locked"_s).toBool();
    st.overlayOnly = state.value(u"overlayOnly"_s).toBool();
    st.hasSettings = state.value(u"hasSettings"_s, true).toBool();
    st.plasmaDesktop = state.value(u"plasmaDesktop"_s).toBool();
    const QStringList otherScreens = state.value(u"otherScreens"_s).toStringList();
    for (const QString &name : otherScreens) {
        st.otherScreens.push_back(name.toStdString());
    }
    st.actions = ownActions(state.value(u"actions"_s).toList());
    st.layout = strings(state.value(u"layout"_s));
    std::vector<std::string> changes;
    const std::string json = ticktock::table::withFormLayouts(ticktock::table::widgetPieDocument(st, &changes), "widget");
    logChanges(changes);
    return QString::fromStdString(json);
}

#include "moc_tablepiemenu.cpp"
