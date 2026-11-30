// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "screens.h"

#include <algorithm>
#include <climits>
#include <numeric>

namespace ticktock::table
{
namespace
{

const Output *find(const std::vector<Output> &outputs, const std::string &name)
{
    for (const auto &o : outputs) {
        if (o.name == name) {
            return &o;
        }
    }
    return nullptr;
}

std::size_t connectedCount(const std::vector<Output> &outputs)
{
    return std::count_if(outputs.begin(), outputs.end(), [](const Output &o) {
        return o.connected;
    });
}

/// Primary first (1), then the other enabled outputs in their old priority
/// order (outputs that had none last, in list order); disabled outputs 0.
void renumber(std::vector<Output> &outputs, const std::string &primary)
{
    std::vector<std::size_t> order(outputs.size());
    std::iota(order.begin(), order.end(), 0);
    std::stable_sort(order.begin(), order.end(), [&](std::size_t a, std::size_t b) {
        auto key = [&](std::size_t i) {
            if (outputs[i].name == primary) {
                return 0u;
            }
            return outputs[i].priority == 0 ? UINT_MAX : outputs[i].priority;
        };
        return key(a) < key(b);
    });
    unsigned next = 1;
    for (const std::size_t i : order) {
        Output &o = outputs[i];
        o.priority = (o.connected && o.enabled) ? next++ : 0;
    }
}

} // namespace

std::optional<ScreenMode> currentScreenMode(const std::vector<Output> &outputs, const std::string &thisOutput)
{
    if (!canChangeScreens(outputs, thisOutput)) {
        return std::nullopt;
    }
    bool othersOn = false;
    bool othersOff = false;
    bool allMirrorThis = true;
    bool anyMirror = false;
    for (const auto &o : outputs) {
        if (!o.connected) {
            continue;
        }
        if (o.name == thisOutput) {
            if (!o.enabled) {
                return std::nullopt;
            }
            anyMirror = anyMirror || !o.replicationSource.empty();
            continue;
        }
        (o.enabled ? othersOn : othersOff) = true;
        anyMirror = anyMirror || (o.enabled && !o.replicationSource.empty());
        allMirrorThis = allMirrorThis && o.replicationSource == thisOutput;
    }
    if (!othersOn) {
        return ScreenMode::OnlyThis;
    }
    if (othersOff) {
        return std::nullopt;
    }
    if (!anyMirror) {
        return ScreenMode::Extend;
    }
    const Output *self = find(outputs, thisOutput);
    if (allMirrorThis && self->replicationSource.empty()) {
        return ScreenMode::Mirror;
    }
    return std::nullopt;
}

bool canChangeScreens(const std::vector<Output> &outputs, const std::string &thisOutput)
{
    const Output *self = find(outputs, thisOutput);
    return self && self->connected && connectedCount(outputs) >= 2;
}

std::optional<std::vector<Output>> planScreens(const std::vector<Output> &outputs, ScreenMode mode, const std::string &thisOutput)
{
    if (!canChangeScreens(outputs, thisOutput)) {
        return std::nullopt;
    }
    std::vector<Output> plan = outputs;
    const Output self = *find(outputs, thisOutput);

    switch (mode) {
    case ScreenMode::Mirror: {
        // Every mirror sits where this screen is (0,0 if it was off).
        const int x = self.enabled ? self.x : 0;
        const int y = self.enabled ? self.y : 0;
        for (auto &o : plan) {
            if (!o.connected) {
                continue;
            }
            o.enabled = true;
            o.x = x;
            o.y = y;
            if (o.name == thisOutput) {
                o.replicationSource.clear();
            } else {
                o.replicationSource = thisOutput;
            }
        }
        renumber(plan, thisOutput);
        return plan;
    }

    case ScreenMode::Extend: {
        if (currentScreenMode(outputs, thisOutput) == ScreenMode::Extend) {
            return plan;
        }
        // The primary stays as it was, if it is on; otherwise this screen.
        std::string primary = thisOutput;
        for (const auto &o : outputs) {
            if (o.connected && o.enabled && o.priority == 1) {
                primary = o.name;
            }
        }
        std::vector<std::size_t> order;
        for (std::size_t i = 0; i < plan.size(); ++i) {
            if (plan[i].connected) {
                order.push_back(i);
            }
        }
        // Outputs sharing a position (mirrors) keep the primary on the left.
        std::stable_sort(order.begin(), order.end(), [&](std::size_t a, std::size_t b) {
            if (plan[a].x != plan[b].x) {
                return plan[a].x < plan[b].x;
            }
            return plan[a].name == primary && plan[b].name != primary;
        });
        int x = 0;
        for (const std::size_t i : order) {
            Output &o = plan[i];
            o.enabled = true;
            o.replicationSource.clear();
            o.x = x;
            o.y = 0;
            x += o.width;
        }
        renumber(plan, primary);
        return plan;
    }

    case ScreenMode::OnlyThis:
        for (auto &o : plan) {
            if (!o.connected) {
                continue;
            }
            o.replicationSource.clear();
            if (o.name == thisOutput) {
                o.enabled = true;
                o.x = 0;
                o.y = 0;
            } else {
                o.enabled = false;
            }
        }
        renumber(plan, thisOutput);
        return plan;
    }
    return std::nullopt;
}

const char *screenModeName(ScreenMode mode)
{
    switch (mode) {
    case ScreenMode::Mirror:
        return "mirror";
    case ScreenMode::Extend:
        return "extend";
    case ScreenMode::OnlyThis:
        return "only-this";
    }
    return "";
}

std::optional<ScreenMode> screenModeFromName(const std::string &name)
{
    for (const ScreenMode m : {ScreenMode::Mirror, ScreenMode::Extend, ScreenMode::OnlyThis}) {
        if (name == screenModeName(m)) {
            return m;
        }
    }
    return std::nullopt;
}

std::string describeScreens(const std::vector<Output> &outputs)
{
    std::string out;
    for (const auto &o : outputs) {
        if (!out.empty()) {
            out += "; ";
        }
        out += o.name;
        if (!o.connected) {
            out += " disconnected";
        } else if (!o.enabled) {
            out += " off";
        } else if (!o.replicationSource.empty()) {
            out += " mirrors " + o.replicationSource;
        } else {
            out += " on " + std::to_string(o.x) + "," + std::to_string(o.y) + " " + std::to_string(o.width) + "x" + std::to_string(o.height);
            if (o.priority == 1) {
                out += " primary";
            }
        }
    }
    return out;
}

} // namespace ticktock::table
