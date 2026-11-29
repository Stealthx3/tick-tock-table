// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepiemenu.h"

#include <tablepie.h>

#include <QVariantList>

QString TablePieMenu::document(const QVariantMap &state) const
{
    using namespace Qt::StringLiterals;
    ticktock::table::TableState st;
    st.screenName = state.value(u"screenName"_s).toString().toStdString();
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
    st.overlayAvailable = flag("overlayAvailable");
    st.canPaste = flag("canPaste");
    st.canCreateFiles = flag("canCreateFiles");
    st.canCreateNote = flag("canCreateNote");
    st.canChangeScreens = flag("canChangeScreens");
    st.canArrangeScreens = flag("canArrangeScreens");
    st.canCreateDesktop = flag("canCreateDesktop");
    st.slideshow = flag("slideshow");
    st.dialAvailable = flag("dialAvailable");
    return QString::fromStdString(ticktock::table::tablePieDocument(st));
}

#include "moc_tablepiemenu.cpp"
