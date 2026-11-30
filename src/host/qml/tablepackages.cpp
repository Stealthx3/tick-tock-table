// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablepackages.h"

#include <KPackage/PackageLoader>

bool TablePackages::installed(const QString &structure, const QString &id) const
{
    return KPackage::PackageLoader::self()->loadPackage(structure, id).isValid();
}

#include "moc_tablepackages.cpp"
