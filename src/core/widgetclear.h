// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Widgets keep clear of The Timepiece's footprint (integration session's
// default, 2026-12-04; no design document says). C++ standard library only.

#pragma once

#include <optional>
#include <vector>

namespace ticktock::table
{

struct Area {
    double x = 0;
    double y = 0;
    double width = 0;
    double height = 0;
};

struct Spot {
    double x = 0;
    double y = 0;
};

/// Where `widget` goes to leave `keepOut`: the nearest position on the
/// `screen` clear of `keepOut` and of the `others`. None when the widget does
/// not overlap `keepOut`, or when no free spot exists (it stays where it is).
std::optional<Spot> clearSpot(const Area &widget, const Area &keepOut, const std::vector<Area> &others, const Area &screen);

} // namespace ticktock::table
