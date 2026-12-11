// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's pies in the user's language (audit P-07): the host translates
// the core's fixed labels in the catalogue tick-tock-table and leaves names
// alone. Uses a test catalogue built from tests/po/de (argv[1]: its locale
// folder).

#include "tablei18n.h"

#include <tablepie.h>

#include <KLocalizedString>

#include <QCoreApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <clocale>
#include <cstdio>

using namespace ticktock::table;

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (argc < 2) {
        std::fprintf(stderr, "usage: %s LOCALEDIR\n", argv[0]);
        return 2;
    }
    KLocalizedString::addDomainLocaleDir("tick-tock-table", QString::fromLocal8Bit(argv[1]));
    KLocalizedString::setLanguages({QStringLiteral("de")});

    TableState st;
    st.desktops = {{"d1", "Work"}};
    st.currentDesktop = "d1";
    const QString doc = host::translateMenuDocument(QString::fromStdString(tablePieDocument(st)));
    const QJsonObject menu = QJsonDocument::fromJson(doc.toUtf8()).object().value(QStringLiteral("menu")).toObject();
    const QJsonArray items = menu.value(QStringLiteral("items")).toArray();
    int failures = 0;
    auto check = [&failures](bool ok, const char *what) {
        if (!ok) {
            std::fprintf(stderr, "FAIL: %s\n", what);
            ++failures;
        }
    };
    check(items.size() == 8, "eight slices");
    check(items.at(0).toObject().value(QStringLiteral("label")).toString() == QStringLiteral("Widgets-de"), "Widgets translated");
    check(items.at(2).toObject().value(QStringLiteral("label")).toString() == QStringLiteral("Paste"), "an untranslated label stays English");
    bool onlyThis = false;
    for (const QJsonValue &v : items) {
        const QJsonObject o = v.toObject();
        if (o.value(QStringLiteral("id")).toString() == QStringLiteral("screens")) {
            for (const QJsonValue &c : o.value(QStringLiteral("items")).toArray()) {
                onlyThis = onlyThis || c.toObject().value(QStringLiteral("label")).toString() == QStringLiteral("Nur dieser");
            }
        }
    }
    check(onlyThis, "a submenu label translated");
    check(host::translateMenuDocument(QStringLiteral("not json")) == QStringLiteral("not json"), "a broken document passes unchanged");
    if (failures == 0) {
        std::printf("ok: the pies' labels are translated\n");
    } else {
        // gettext ignores the language in the C locale.
        std::fprintf(stderr, "messages locale: %s\n", std::setlocale(LC_MESSAGES, nullptr));
    }
    return failures == 0 ? 0 : 1;
}
