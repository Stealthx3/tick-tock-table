// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "widgetclear.h"

#include <algorithm>

namespace ticktock::table
{
namespace
{
bool overlaps(const Area &a, const Area &b)
{
    return a.width > 0 && a.height > 0 && b.width > 0 && b.height > 0 && a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height
        && b.y < a.y + a.height;
}
}

std::optional<Spot> clearSpot(const Area &widget, const Area &keepOut, const std::vector<Area> &others, const Area &screen)
{
    if (!overlaps(widget, keepOut)) {
        return std::nullopt;
    }
    std::vector<Area> blocks = others;
    blocks.push_back(keepOut);
    // The nearest free position always touches a block's or the screen's edge
    // on each axis, or keeps the widget's own coordinate.
    std::vector<double> xs{widget.x, screen.x, screen.x + screen.width - widget.width};
    std::vector<double> ys{widget.y, screen.y, screen.y + screen.height - widget.height};
    for (const Area &b : blocks) {
        xs.insert(xs.end(), {b.x - widget.width, b.x + b.width});
        ys.insert(ys.end(), {b.y - widget.height, b.y + b.height});
    }
    std::optional<Spot> best;
    double bestDistance = 0;
    for (double x : xs) {
        for (double y : ys) {
            const Area at{x, y, widget.width, widget.height};
            if (x < screen.x || y < screen.y || x + at.width > screen.x + screen.width || y + at.height > screen.y + screen.height
                || std::any_of(blocks.begin(), blocks.end(), [&](const Area &b) { return overlaps(at, b); })) {
                continue;
            }
            const double distance = (x - widget.x) * (x - widget.x) + (y - widget.y) * (y - widget.y);
            if (!best || distance < bestDistance) {
                best = Spot{x, y};
                bestDistance = distance;
            }
        }
    }
    return best;
}

} // namespace ticktock::table
