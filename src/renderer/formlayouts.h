// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The person's order for a pie opened as a fan (themes docs/pie-layouts.md):
// ticktockrc [Layouts] "<id>@fan" and "<id>@corner", which the pie engine
// applies when it opens the pie in that form; and their custom slice icons
// ([Icons][<id>]), applied by the same call. Only in a build with the pie
// engine's core; without it the document stays as it is.

#pragma once

#ifdef TICKTOCK_WITH_PIEENGINE
#include <menuformat.h>
#endif

#include <string>

namespace ticktock::table
{

inline std::string withFormLayouts(const std::string &document, [[maybe_unused]] const std::string &pieId, [[maybe_unused]] const std::string &configFile = {})
{
#ifdef TICKTOCK_WITH_PIEENGINE
    ticktock::pieengine::MenuReadResult read = ticktock::pieengine::readMenu(document);
    if (read.menu) {
        // Rewritten only when something was applied (an order, or a custom
        // icon): the engine's writer leaves out values that are its defaults.
        const std::string before = ticktock::pieengine::writeMenu(*read.menu, false);
        ticktock::pieengine::applyPieLayouts(*read.menu, pieId, configFile);
        std::string after = ticktock::pieengine::writeMenu(*read.menu, false);
        if (after != before) {
            return after;
        }
    }
#endif
    return document;
}

} // namespace ticktock::table
