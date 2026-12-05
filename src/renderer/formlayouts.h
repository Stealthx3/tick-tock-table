// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The person's order for a pie opened as a fan (themes docs/pie-layouts.md):
// ticktockrc [Layouts] "<id>@fan" and "<id>@corner", which the pie engine
// applies when it opens the pie in that form. Only in a build with the pie
// engine's core; without it the document stays as it is.

#pragma once

#ifdef TICKTOCK_WITH_PIEENGINE
#include <menuformat.h>
#endif

#include <string>

namespace ticktock::table
{

#ifdef TICKTOCK_WITH_PIEENGINE
inline bool hasFormLayouts(const ticktock::pieengine::MenuItem &item)
{
    if (item.layouts.fan || item.layouts.corner) {
        return true;
    }
    for (const ticktock::pieengine::MenuItem &child : item.items) {
        if (hasFormLayouts(child)) {
            return true;
        }
    }
    return false;
}
#endif

inline std::string withFormLayouts(const std::string &document, [[maybe_unused]] const std::string &pieId, [[maybe_unused]] const std::string &configFile = {})
{
#ifdef TICKTOCK_WITH_PIEENGINE
    ticktock::pieengine::MenuReadResult read = ticktock::pieengine::readMenu(document);
    if (read.menu) {
        ticktock::pieengine::applyPieLayouts(*read.menu, pieId, configFile);
        // Rewritten only when there is an order to carry: the engine's writer
        // leaves out values that are its defaults.
        if (hasFormLayouts(read.menu->root)) {
            return ticktock::pieengine::writeMenu(*read.menu, false);
        }
    }
#endif
    return document;
}

} // namespace ticktock::table
