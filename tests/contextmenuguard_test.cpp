// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// ContextMenuGuard: a context-menu event at (0, 0) on a window with no active
// focus item crashed Qt 6.11 (a right-press on the screen's top-left pixel
// took plasmashell down, 2026-11-30). The guard swallows exactly that event
// and lets every other one through.

#include "contextmenuguard.h"

#include <QContextMenuEvent>
#include <QGuiApplication>
#include <QQuickItem>
#include <QQuickWindow>

#include <cstdio>
#include <cstdlib>

namespace
{
int failures = 0;

void check(bool ok, const char *what)
{
    if (!ok) {
        std::fprintf(stderr, "FAIL: %s\n", what);
        ++failures;
    }
}

class Probe : public ContextMenuGuard
{
public:
    using ContextMenuGuard::eventFilter;
};

// Counts the context-menu events that reach the scene.
class Catcher : public QQuickItem
{
public:
    int seen = 0;

protected:
    bool event(QEvent *event) override
    {
        if (event->type() == QEvent::ContextMenu) {
            ++seen;
            event->accept();
            return true;
        }
        return QQuickItem::event(event);
    }
};
}

int main(int argc, char **argv)
{
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);

    QQuickWindow window;
    window.resize(200, 200);
    Catcher catcher;
    catcher.setParentItem(window.contentItem());
    catcher.setSize(QSizeF(200, 200));
    // --unguarded: sends the event with no guard, to show the bug this
    // Qt has (it crashes where Qt is affected). Not run by ctest.
    if (argc > 1 && qstrcmp(argv[1], "--unguarded") == 0) {
        QContextMenuEvent event(QContextMenuEvent::Mouse, QPoint(0, 0), QPoint(0, 0));
        QCoreApplication::sendEvent(&window, &event);
        std::printf("unguarded: no crash, this Qt is not affected\n");
        return EXIT_SUCCESS;
    }

    Probe guard;
    guard.setWindow(&window);
    check(guard.window() == &window, "the guard did not take its window");
    check(window.activeFocusItem() == nullptr, "the test window must have no active focus item");

    QContextMenuEvent atOrigin(QContextMenuEvent::Mouse, QPoint(0, 0), QPoint(0, 0));
    check(guard.eventFilter(&window, &atOrigin), "a context-menu event at (0, 0) with no focus item was let through");
    QContextMenuEvent keyboard(QContextMenuEvent::Keyboard, QPoint(), QPoint());
    check(guard.eventFilter(&window, &keyboard), "a keyboard context-menu event with no focus item was let through");
    QContextMenuEvent elsewhere(QContextMenuEvent::Mouse, QPoint(5, 5), QPoint(5, 5));
    check(!guard.eventFilter(&window, &elsewhere), "a context-menu event at (5, 5) was swallowed");
    QContextMenuEvent other(QContextMenuEvent::Mouse, QPoint(0, 0), QPoint(0, 0));
    QQuickWindow otherWindow;
    check(!guard.eventFilter(&otherWindow, &other), "an event for another window was swallowed");

    // End to end, through the window: Qt 6.11 dereferences a null focus item
    // here without the guard; with it the window lives, and other events
    // still reach the scene.
    QContextMenuEvent sentAtOrigin(QContextMenuEvent::Mouse, QPoint(0, 0), QPoint(0, 0));
    QCoreApplication::sendEvent(&window, &sentAtOrigin);
    check(catcher.seen == 0, "the event at (0, 0) reached the scene");
    QContextMenuEvent sentElsewhere(QContextMenuEvent::Mouse, QPoint(20, 20), QPoint(20, 20));
    QCoreApplication::sendEvent(&window, &sentElsewhere);
    check(catcher.seen == 1, "the event at (20, 20) did not reach the scene");

    guard.setWindow(nullptr);
    check(guard.window() == nullptr, "the guard kept its window");

    if (failures == 0) {
        std::printf("ok: the context-menu guard\n");
    }
    return failures == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
