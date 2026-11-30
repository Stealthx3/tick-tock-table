// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Screens slice of the Table pie (artbook rule 5.9): Mirror, Extend and
// Only this, as a new output layout computed from the current one. The host
// reads the layout from libkscreen, asks for a plan here and applies it; this
// file only decides positions, which outputs are on and which one mirrors
// which. C++ standard library only.
//
// "This screen" is always the one the pie opened on (rule 5.9: the pie opens
// on the screen under the pointer).

#pragma once

#include <optional>
#include <string>
#include <vector>

namespace ticktock::table
{

/// One output as the host sees it.
struct Output {
    std::string name; ///< The connector name, stable across sessions, such as "DP-1". Also the Wayland output name.
    bool connected = true;
    bool enabled = true;
    int x = 0; ///< Logical position.
    int y = 0;
    int width = 0; ///< Logical size: the mode's size divided by the scale.
    int height = 0;
    unsigned priority = 0; ///< 1 is the primary output; 0 when disabled.
    std::string replicationSource; ///< The output this one mirrors, empty when none.
};

enum class ScreenMode {
    Mirror, ///< Every connected output on, showing this screen.
    Extend, ///< Every connected output on, side by side (the default, shell settings list).
    OnlyThis, ///< This screen on, every other output off.
};

/// The mode the layout is in, seen from `thisOutput`, or nothing when it is
/// none of the three (for example two of three outputs extended).
std::optional<ScreenMode> currentScreenMode(const std::vector<Output> &outputs, const std::string &thisOutput);

/// Whether Mirror, Extend and Only this can do anything: two or more outputs
/// connected and this one among them.
bool canChangeScreens(const std::vector<Output> &outputs, const std::string &thisOutput);

/// The layout `mode` asks for, from the current one, or nothing when it cannot
/// be done (one output, or `thisOutput` unknown or not connected).
/// Outputs that are not connected are returned unchanged.
///
/// - Mirror: every connected output on, at this screen's position, mirroring
///   it; this screen stays primary.
/// - Extend: every connected output on, with no mirroring. A layout that is
///   already extended keeps its positions. Otherwise the outputs line up left
///   to right in the order of their last positions (the primary first among
///   outputs at the same place, such as mirrors), top edges aligned, and the
///   primary stays as it was (this screen, if no output on was primary).
/// - Only this: this screen on at 0,0 and primary; every other output off.
std::optional<std::vector<Output>> planScreens(const std::vector<Output> &outputs, ScreenMode mode, const std::string &thisOutput);

/// "mirror", "extend" or "only-this": the Table pie's `table.screens` args.mode.
const char *screenModeName(ScreenMode mode);
std::optional<ScreenMode> screenModeFromName(const std::string &name);

/// A one-line description of a layout for logs and tests, outputs in the given
/// order: "DP-1 on 0,0 1920x1080 primary; HDMI-1 mirrors DP-1; eDP-1 off".
std::string describeScreens(const std::vector<Output> &outputs);

} // namespace ticktock::table
