// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Screens slice of the Table pie (artbook rule 5.9) on libkscreen: reads
// the output layout, keeps it current, and applies Mirror, Extend or Only
// this as planned by the core (screens.h). Built without libkscreen it is
// never available, and the slices stay dimmed.

#pragma once

#include <QObject>
#include <QString>
#include <qqmlregistration.h>

#include <memory>

class ScreenLayoutPrivate;

class ScreenLayout : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    /// The output the Table is on, by connector name (QScreen::name on Wayland).
    Q_PROPERTY(QString screenName READ screenName WRITE setScreenName NOTIFY changed)
    /// libkscreen answered and the layout is known.
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    /// Mirror, Extend and Only this can do something from this screen.
    Q_PROPERTY(bool canChange READ canChange NOTIFY changed)
    /// "mirror", "extend", "only-this", or empty when the layout is none of them.
    Q_PROPERTY(QString mode READ mode NOTIFY changed)
    /// The layout in one line (core describeScreens), for logs and tests.
    Q_PROPERTY(QString description READ description NOTIFY changed)

public:
    explicit ScreenLayout(QObject *parent = nullptr);
    ~ScreenLayout() override;

    QString screenName() const;
    void setScreenName(const QString &name);
    bool available() const;
    bool canChange() const;
    QString mode() const;
    QString description() const;

    /// Applies "mirror", "extend" or "only-this" from this screen. False when
    /// it cannot (unknown mode, one output, libkscreen missing or busy).
    Q_INVOKABLE bool apply(const QString &mode);

    /// After apply: puts back the layout from before it (audit M-01: Keep or
    /// Revert, reverted after 15 s without an answer). False when there is
    /// nothing to put back.
    Q_INVOKABLE bool revert();
    /// After apply: the new layout stays; nothing to revert any more.
    Q_INVOKABLE void keep();

Q_SIGNALS:
    void changed();
    void availableChanged();
    /// After apply: whether the compositor took the layout, and the layout then.
    void applied(bool ok, const QString &description);
    /// After revert: whether the compositor took the old layout back.
    void reverted(bool ok, const QString &description);

private:
    std::unique_ptr<ScreenLayoutPrivate> d;
};
