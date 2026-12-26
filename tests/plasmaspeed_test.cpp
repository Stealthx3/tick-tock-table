// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table reads Plasma's global animation speed (kdeglobals [KDE]
// AnimationDurationFactor) through the real KConfig cascade, in a private
// XDG_CONFIG_HOME, and follows a change of it live.

#include "plasmaspeed.h"
#include "summonkeyconfig.h"

#include <KConfig>
#include <KConfigGroup>

#include <QCoreApplication>
#include <QDir>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

class PlasmaSpeedTest : public QObject
{
    Q_OBJECT

    static void setTicktock(const QString &group, const QString &key, const QString &value)
    {
        KConfig c(QStringLiteral("ticktockrc"));
        if (value.isNull()) {
            c.group(group).deleteEntry(key);
        } else {
            c.group(group).writeEntry(key, value);
        }
    }
    static void setPlasma(const std::optional<double> &factor, KConfigBase::WriteConfigFlags notify = KConfigBase::Normal)
    {
        KConfig c(QStringLiteral("kdeglobals"));
        if (factor) {
            c.group(QStringLiteral("KDE")).writeEntry("AnimationDurationFactor", *factor, notify);
        } else {
            c.group(QStringLiteral("KDE")).deleteEntry("AnimationDurationFactor", notify);
        }
    }

private Q_SLOTS:
    void init()
    {
        QFile::remove(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/ticktockrc"));
        QFile::remove(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/kdeglobals"));
        QFile::remove(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/kglobalshortcutsrc"));
    }

    void plasmaKeyWins()
    {
        setTicktock(QStringLiteral("Animation"), QStringLiteral("AllEffects"), QStringLiteral("slower"));
        setPlasma(0.5);
        PlasmaSpeed s;
        QCOMPARE(s.allEffects(), 0.5);
        QCOMPARE(s.speedFactor(QStringLiteral("WidgetOverlaySpeed")), 0.5);
    }
    void plasmaZeroIsInstant()
    {
        setPlasma(0.0);
        PlasmaSpeed s;
        QCOMPARE(s.allEffects(), 0.0);
    }
    void oldKeyWhenPlasmaAbsentAndNotMoved()
    {
        setTicktock(QStringLiteral("Animation"), QStringLiteral("AllEffects"), QStringLiteral("slower"));
        PlasmaSpeed s;
        QCOMPARE(s.allEffects(), 2.0);
        QCOMPARE(s.speedFactor(QStringLiteral("WallpaperChangeSpeed")), 2.0);
    }
    void oldKeyIgnoredAfterMoved()
    {
        setTicktock(QStringLiteral("Animation"), QStringLiteral("AllEffects"), QStringLiteral("off"));
        setTicktock(QStringLiteral("Animation"), QStringLiteral("MovedToPlasma"), QStringLiteral("true"));
        PlasmaSpeed s;
        QCOMPARE(s.allEffects(), 1.0); // Plasma's key unset: standard
        setPlasma(2.0);
        s.reparse();
        QCOMPARE(s.allEffects(), 2.0);
    }
    void perEffectKeyStillWins()
    {
        setPlasma(0.0);
        setTicktock(QStringLiteral("Table"), QStringLiteral("WidgetOverlaySpeed"), QStringLiteral("slower"));
        PlasmaSpeed s;
        QCOMPARE(s.speedFactor(QStringLiteral("WidgetOverlaySpeed")), 2.0);
        QCOMPARE(s.speedFactor(QStringLiteral("WallpaperChangeSpeed")), 0.0);
    }
    void summonKeyMoveIsOneTimeAndKeepsTheKey()
    {
        using ticktock::table::KeyMove;
        QCOMPARE(SummonKeyConfig::pendingMove(), KeyMove::None);
        setTicktock(QStringLiteral("Table"), QStringLiteral("OverlaySummonKey"), QStringLiteral("false"));
        QCOMPARE(SummonKeyConfig::pendingMove(), KeyMove::Unbind);
        SummonKeyConfig::markMoved();
        QCOMPARE(SummonKeyConfig::pendingMove(), KeyMove::None);
        KConfig c(QStringLiteral("ticktockrc"));
        QVERIFY(c.group(QStringLiteral("Table")).hasKey("OverlaySummonKey")); // never deleted
        QVERIFY(c.group(QStringLiteral("Table")).readEntry("OverlaySummonKeyMovedToPlasma", false));
        setTicktock(QStringLiteral("Table"), QStringLiteral("OverlaySummonKeyMovedToPlasma"), QString());
        setTicktock(QStringLiteral("Table"), QStringLiteral("OverlaySummonKey"), QStringLiteral("true"));
        QCOMPARE(SummonKeyConfig::pendingMove(), KeyMove::MarkOnly);
    }
    void shortcutKnownEvenWhenUnbound()
    {
        QVERIFY(!SummonKeyConfig::shortcutKnown(QStringLiteral("activate widget 7")));
        {
            KConfig c(QStringLiteral("kglobalshortcutsrc"), KConfig::SimpleConfig);
            c.group(QStringLiteral("plasmashell")).writeEntry("activate widget 7", QStringLiteral("none,Meta+Space,Activate Widget"));
        }
        QVERIFY(SummonKeyConfig::shortcutKnown(QStringLiteral("activate widget 7")));
        QVERIFY(!SummonKeyConfig::shortcutKnown(QStringLiteral("activate widget 8")));
    }
    void liveChangeOfKdeglobals()
    {
        PlasmaSpeed s;
        QCOMPARE(s.allEffects(), 1.0);
        QSignalSpy spy(&s, &PlasmaSpeed::changed);
        setPlasma(2.0, KConfigBase::Notify);
        if (!spy.wait(3000)) {
            QSKIP("no session bus here: the change notification cannot arrive (run under dbus-run-session)");
        }
        QCOMPARE(s.allEffects(), 2.0);
        spy.clear();
        setPlasma(std::nullopt, KConfigBase::Notify); // the KCM deletes its key at 1x
        QVERIFY(spy.wait(3000));
        QCOMPARE(s.allEffects(), 1.0);
    }
};

int main(int argc, char **argv)
{
    // A private config home: nothing of the real session is read or written.
    static QTemporaryDir home;
    qputenv("XDG_CONFIG_HOME", home.path().toLocal8Bit());
    qputenv("XDG_CONFIG_DIRS", home.path().toLocal8Bit());
    QCoreApplication app(argc, argv);
    PlasmaSpeedTest t;
    return QTest::qExec(&t, argc, argv);
}

#include "plasmaspeed_test.moc"
