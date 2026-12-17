// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table pie for QML: turns what the host knows (a map, see document())
// into a menu document for org.ticktock.pieengine's PieController.summonJson.
// The menu itself is built in the core (tablepie.h); this is glue only.

#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <qqmlregistration.h>

class TablePieMenu : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// Keys of `state` (all optional): screenName (string), screenCount
    /// (number), desktops (list of
    /// {id, name}), currentDesktop (string), and the booleans widgetsLocked,
    /// overlayAvailable, canPaste, canCreateFiles,
    /// canChangeScreens, canArrangeScreens, canCreateDesktop, slideshow,
    /// dialAvailable, plasmaDesktop, and screenMode ("mirror", "extend" or
    /// "only-this") (the fields of ticktock::table::TableState).
    Q_INVOKABLE QString document(const QVariantMap &state) const;

    /// The widget pie (rule 2.39). Keys of `state` (all optional): id, name
    /// (strings), widgetsLocked, locked, overlayOnly, hasSettings, plasmaDesktop,
    /// otherScreens (list of screen names) and actions (list of {label, icon,
    /// enabled, name}; name is the QAction's objectName, which keys the
    /// action; an "&" accelerator marker in a label is removed here).
    Q_INVOKABLE QString widgetDocument(const QVariantMap &state) const;

    /// The stable keys of a widget's own actions (the `actions` list of
    /// widgetDocument): what args.action of a chosen one names.
    Q_INVOKABLE QStringList ownActionKeys(const QVariantList &actions) const;
};
