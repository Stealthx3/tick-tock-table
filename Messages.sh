#!/bin/sh
# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Extracts the Table's words into one catalogue, tick-tock-table (audit
# P-07): the host's C++ (i18n, i18nc and the kli18nc table of the pies'
# labels) and every QML package (i18nd and i18ndc with that domain). Run by
# KDE's scripty conventions, or by hand with XGETTEXT and podir set.
$XGETTEXT $(find src/host -name '*.cpp' -o -name '*.h' -o -name '*.qml' | sort) -o "$podir/tick-tock-table.pot"
