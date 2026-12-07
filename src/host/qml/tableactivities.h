// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Tables of the activity in use. plasmashell keeps another activity's
// Tables loaded once that activity was shown, with no screen number; after a
// login a Table can also wait with none. So "the first screen's Table" is not
// one Table, and these must not act as if it were:
// - the ambiance plays once (rule 1.18): every Table enrolls here, and the
//   one elected (ticktock::table::ambianceOwner) loads the player;
// - the overlay router and AddLauncher take only the current activity's
//   Tables (the Table's onCurrentActivity, from currentActivity here).
// One object for the whole plasmashell process, as OverlayRouter is.
//
// The activity in use comes from kactivitymanagerd (org.kde.ActivityManager,
// CurrentActivity and its CurrentActivityChanged signal). Without it, it is
// empty, and every Table counts as current.

#pragma once

#include <QList>
#include <QObject>
#include <QPointer>
#include <qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

class TableActivities : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    /// The activity in use, by id; empty without kactivitymanagerd.
    Q_PROPERTY(QString currentActivity READ currentActivity NOTIFY currentActivityChanged)
    /// The Table that plays the ambiance, or null.
    Q_PROPERTY(QObject *ambianceOwner READ ambianceOwner NOTIFY ambianceOwnerChanged)

public:
    static TableActivities *instance();
    static TableActivities *create(QQmlEngine *, QJSEngine *);

    QString currentActivity() const;
    QObject *ambianceOwner() const;

    /// A Table (its root item), with its containment's id, its screen number
    /// (Plasmoid.screen) and whether its activity is the one in use. Called
    /// again whenever the screen or the activity changes.
    Q_INVOKABLE void enroll(QObject *table, int containmentId, int screen, bool current);
    Q_INVOKABLE void withdraw(QObject *table);

Q_SIGNALS:
    void currentActivityChanged();
    void ambianceOwnerChanged();

private Q_SLOTS:
    void setCurrentActivity(const QString &id);

private:
    explicit TableActivities(QObject *parent = nullptr);
    void elect();

    struct Entry {
        QPointer<QObject> table;
        int containmentId = 0;
        int screen = -1;
        bool current = true;
    };
    QList<Entry> m_tables;
    QString m_current;
    QPointer<QObject> m_owner;
};
