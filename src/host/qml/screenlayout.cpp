// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "screenlayout.h"

#include <screens.h>

#include <QDebug>
#include <QRect>
#include <QSizeF>

#include <algorithm>

#ifdef TICKTOCK_WITH_KSCREEN
#include <KScreen/Config>
#include <KScreen/ConfigMonitor>
#include <KScreen/GetConfigOperation>
#include <KScreen/Mode>
#include <KScreen/Output>
#include <KScreen/SetConfigOperation>
#endif

using namespace ticktock::table;

class ScreenLayoutPrivate
{
public:
    QString screenName;
    std::vector<Output> outputs;
    bool available = false;
    bool busy = false;
#ifdef TICKTOCK_WITH_KSCREEN
    KScreen::ConfigPtr config;
    KScreen::ConfigPtr previous; ///< The layout before the last apply, until kept or reverted.

    void read()
    {
        outputs.clear();
        if (!config) {
            return;
        }
        const KScreen::OutputList list = config->outputs();
        for (const KScreen::OutputPtr &o : list) {
            Output out;
            out.name = o->name().toStdString();
            out.connected = o->isConnected();
            out.enabled = o->isEnabled();
            out.x = o->pos().x();
            out.y = o->pos().y();
            QSize size = o->isEnabled() ? o->geometry().size() : QSize();
            if (size.isEmpty()) {
                // An output that is off has no current mode: its preferred one.
                if (const KScreen::ModePtr m = o->mode(o->preferredModeId())) {
                    size = (QSizeF(m->size()) / (o->scale() > 0 ? o->scale() : 1.0)).toSize();
                }
            }
            out.width = size.width();
            out.height = size.height();
            out.priority = o->isEnabled() ? o->priority() : 0;
            if (o->replicationSource() != 0) {
                if (const KScreen::OutputPtr source = config->output(o->replicationSource())) {
                    out.replicationSource = source->name().toStdString();
                }
            }
            outputs.push_back(std::move(out));
        }
        // By name, so logs and plans do not depend on the backend's ids.
        std::sort(outputs.begin(), outputs.end(), [](const Output &a, const Output &b) {
            return a.name < b.name;
        });
    }
#endif
};

ScreenLayout::ScreenLayout(QObject *parent)
    : QObject(parent)
    , d(std::make_unique<ScreenLayoutPrivate>())
{
#ifdef TICKTOCK_WITH_KSCREEN
    connect(new KScreen::GetConfigOperation(), &KScreen::ConfigOperation::finished, this, [this](KScreen::ConfigOperation *op) {
        if (op->hasError()) {
            qWarning() << "tick-tock-table: libkscreen could not read the screens:" << op->errorString();
            return;
        }
        d->config = qobject_cast<KScreen::GetConfigOperation *>(op)->config();
        KScreen::ConfigMonitor::instance()->addConfig(d->config);
        connect(KScreen::ConfigMonitor::instance(), &KScreen::ConfigMonitor::configurationChanged, this, [this] {
            d->read();
            Q_EMIT changed();
        });
        d->available = true;
        d->read();
        Q_EMIT changed();
        Q_EMIT availableChanged();
    });
#endif
}

ScreenLayout::~ScreenLayout() = default;

QString ScreenLayout::screenName() const
{
    return d->screenName;
}

void ScreenLayout::setScreenName(const QString &name)
{
    if (d->screenName != name) {
        d->screenName = name;
        Q_EMIT changed();
    }
}

bool ScreenLayout::available() const
{
    return d->available;
}

bool ScreenLayout::canChange() const
{
    return d->available && canChangeScreens(d->outputs, d->screenName.toStdString());
}

QString ScreenLayout::mode() const
{
    const auto m = currentScreenMode(d->outputs, d->screenName.toStdString());
    return m ? QString::fromLatin1(screenModeName(*m)) : QString();
}

QString ScreenLayout::description() const
{
    return QString::fromStdString(describeScreens(d->outputs));
}

bool ScreenLayout::apply(const QString &modeName)
{
    const auto mode = screenModeFromName(modeName.toStdString());
    if (!mode || !canChange() || d->busy) {
        return false;
    }
    const auto plan = planScreens(d->outputs, *mode, d->screenName.toStdString());
    if (!plan) {
        return false;
    }
#ifdef TICKTOCK_WITH_KSCREEN
    const KScreen::ConfigPtr next = d->config->clone();
    const KScreen::OutputList list = next->outputs();
    for (const Output &want : *plan) {
        KScreen::OutputPtr target;
        for (const KScreen::OutputPtr &o : list) {
            if (o->name().toStdString() == want.name) {
                target = o;
            }
        }
        if (!target || !want.connected) {
            continue;
        }
        target->setEnabled(want.enabled);
        if (want.enabled && !target->currentMode()) {
            target->setCurrentModeId(target->preferredModeId());
        }
        target->setPos(QPoint(want.x, want.y));
        int source = 0;
        for (const KScreen::OutputPtr &o : list) {
            if (!want.replicationSource.empty() && o->name().toStdString() == want.replicationSource) {
                source = o->id();
            }
        }
        target->setReplicationSource(source);
        if (want.enabled) {
            target->setPriority(want.priority);
        }
    }
    if (!KScreen::Config::canBeApplied(next)) {
        qWarning() << "tick-tock-table: libkscreen refuses the layout" << QString::fromStdString(describeScreens(*plan));
        return false;
    }
    d->busy = true;
    d->previous = d->config->clone();
    connect(new KScreen::SetConfigOperation(next), &KScreen::ConfigOperation::finished, this, [this](KScreen::ConfigOperation *op) {
        d->busy = false;
        const bool ok = !op->hasError();
        if (!ok) {
            qWarning() << "tick-tock-table: the compositor refused the screen layout:" << op->errorString();
        }
        // Read back what the compositor made of it.
        connect(new KScreen::GetConfigOperation(), &KScreen::ConfigOperation::finished, this, [this, ok](KScreen::ConfigOperation *get) {
            if (!get->hasError()) {
                d->config = qobject_cast<KScreen::GetConfigOperation *>(get)->config();
                KScreen::ConfigMonitor::instance()->addConfig(d->config);
                d->read();
                Q_EMIT changed();
            }
            Q_EMIT applied(ok, description());
        });
    });
    return true;
#else
    return false;
#endif
}

bool ScreenLayout::revert()
{
#ifdef TICKTOCK_WITH_KSCREEN
    if (!d->previous || d->busy) {
        return false;
    }
    const KScreen::ConfigPtr old = d->previous;
    d->previous.reset();
    d->busy = true;
    connect(new KScreen::SetConfigOperation(old), &KScreen::ConfigOperation::finished, this, [this](KScreen::ConfigOperation *op) {
        d->busy = false;
        const bool ok = !op->hasError();
        if (!ok) {
            qWarning() << "tick-tock-table: the compositor refused the old screen layout:" << op->errorString();
        }
        connect(new KScreen::GetConfigOperation(), &KScreen::ConfigOperation::finished, this, [this, ok](KScreen::ConfigOperation *get) {
            if (!get->hasError()) {
                d->config = qobject_cast<KScreen::GetConfigOperation *>(get)->config();
                KScreen::ConfigMonitor::instance()->addConfig(d->config);
                d->read();
                Q_EMIT changed();
            }
            Q_EMIT reverted(ok, description());
        });
    });
    return true;
#else
    return false;
#endif
}

void ScreenLayout::keep()
{
#ifdef TICKTOCK_WITH_KSCREEN
    d->previous.reset();
#endif
}

#include "moc_screenlayout.cpp"
