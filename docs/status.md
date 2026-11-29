# Status

## Milestone M0 (Groundwork): done, in review

Pull request from branch `m0-groundwork`:

- CMake skeleton with the layer split (plan section 4): a core target (`src/core`, `TickTock::TableCore`, C++ standard library only), a renderer QML module (`src/renderer`, `org.ticktock.table` on Qt Quick, linking the core), a host target (`src/host`, `TickTock::TableHost`) that links libplasma only to prove the dependency resolves. All of it is a placeholder: the core only reports its version, and the QML module only exposes it as `ModuleInfo.coreVersion`.
- One placeholder test (`tick-tock-table.core.version`).
- An exported, versioned CMake package: `find_package(TickTockTable 0.1 REQUIRED)`; `tests/consumer` checks it after install.
- CI: `plasma-free` and `with-plasma` jobs on Arch Linux containers, and a REUSE lint job.
- Build and test commands in `CLAUDE.md`; workstation standards (lab, PII, phone alerts) set up.

Checked in the lab guest (2026-11-29): builds and passes its test on its own and inside the tick-tock-shell integration build, with no Plasma installed and against Plasma 6.8.3 and 6.6.7 for the host layer; the installed package is found by `tests/consumer`.

## Next

After M1: the shell package's `layout.js` creating an empty Table. tick-tock-shell's M0 shell package already has a placeholder `layout.js` with no panels and no widgets; the Table takes it over.

## Open points

- See the release 1 plan, section 10, for design points this component touches.
- Placeholder names chosen at M0 by the integration session, not by a design document: CMake package `TickTockTable`, targets `TickTock::TableCore`/`TickTock::TableHost`, QML URI `org.ticktock.table`. To confirm or rename before other projects depend on them.
- Toolchain minimums (CMake 3.24, Qt 6.8, KDE Frameworks 6.13) are the lowest that Debian 13 brings; whether release 1 needs lower or higher ones follows from the 6.6 LTS question (plan section 10).
- Upstream packaging bug: `PlasmaConfig.cmake` (libplasma, seen on Plasma 6.6.7 in Ubuntu 26.04) links `KF6::ConfigCore` without finding KF6Config, so `find_package(Plasma)` fails alone. Worked around in `CMakeLists.txt` by finding `KF6 Config` first. To report upstream (KDE foundations p. 11).

## Interface needs

- None recorded yet.
