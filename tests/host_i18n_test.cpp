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
#include <cstring>

using namespace ticktock::table;

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (argc < 2) {
        std::fprintf(stderr, "usage: %s LOCALEDIR\n", argv[0]);
        return 2;
    }
    // gettext ignores the language it is given in C and C.UTF-8, which is
    // what CI's containers run in; a Plasma session always has a real locale.
    // Any installed one will do: the language is set below.
    const auto isC = [](const char *name) {
        return name == nullptr || std::strcmp(name, "POSIX") == 0 || std::strcmp(name, "C") == 0 || std::strncmp(name, "C.", 2) == 0;
    };
    if (isC(std::setlocale(LC_MESSAGES, nullptr))) {
        for (const char *name : {"en_US.UTF-8", "en_GB.UTF-8", "de_DE.UTF-8", "fr_FR.UTF-8", "en_US.utf8", "de_DE.utf8"}) {
            if (std::setlocale(LC_MESSAGES, name) != nullptr) {
                break;
            }
        }
    }
    if (isC(std::setlocale(LC_MESSAGES, nullptr))) {
        std::printf("skip: no locale but C installed, and gettext ignores the language there\n");
        return 77;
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
        std::fprintf(stderr, "messages locale: %s\n", std::setlocale(LC_MESSAGES, nullptr));
    }
    return failures == 0 ? 0 : 1;
}
