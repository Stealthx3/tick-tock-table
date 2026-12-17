## The ambiance plays in the shell's own sound stream: in review (branch `ambiance-shell-stream`)

Found by the sounds audit (2026-12-16, row 8): while the ambiance plays, Qt's media player decodes the 4 s loop again and again, and keeps the processor awake for as long as the Table is up.

- `AmbiancePlayer.qml` keeps the fades, the pause at silence and the fade over at a theme change, and hands the sound to the first of its `outputs` that can play it:
  - `AmbianceStream.qml`: tick-tock-themes' `LoopSound`, a loop in the stream the feedback sounds play in ("Tick-Tock sounds", the PipeWire backend). Decoded once, no seam, a mono file 3 dB down in each channel as before.
  - `AmbianceMedia.qml`: Qt's media player, as before, where the first cannot (themes without `LoopSound`, no PipeWire, `TICKTOCK_SOUND_BACKEND=qt`).
- Unchanged: one player for the whole session, the 1500 ms fade in and quick fade out, the volume settings and All sounds, silent in Do not disturb, behind a fullscreen window and while music plays (all in `TableAmbiance.qml` and the core), and the log lines the e2e tests read. The log also says which way it plays ("ambiance plays through ...").

**Measured on the Dell** (Qt 6.11.2, PipeWire 1.6.8) with the shell's sound harness (`tools/sound`, scenario `ambiance`: the player alone with Ember's loop, a PipeWire of its own with a null sink at 1024 frames, 30 s from `/proc/<pid>/task/*/schedstat` and voluntary context switches; three runs each, taken in turn):

| While it plays | Before (Qt's media player) | After (the shell's stream) |
|---|---|---|
| Wakeups a second, the whole program | 184, 190, 189 | 47, 47, 47 |
| Processor, ms a second | 17.4, 17.7, 17.8 | 3.7, 3.8, 3.8 |
| Level in each channel, of the file's | 0.707 | 0.707 |
| Samples in 12 s (3 seams) that are not the loop's | 0 | 0 |

What is left is PipeWire's data loop, once a cycle (48000 / 1024 = 47); the media player's decoder, demuxer and stream threads (about 120 wakeups) and the GUI thread's 20 are gone.

Two more cases, run the same way:

| | Before | After |
|---|---|---|
| Faded to silence and paused (Do not disturb, fullscreen, music; two runs) | 94 wakeups and 61 ms a second, both runs: the paused media player keeps its PipeWire stream and audio thread running | 0 and 0: the stream rests a second after the fade |
| The sound server restarts while it plays (`--restart`) | silent from then on | back, with no seam |

- Tests: `renderer.qml` `AmbiancePlayer` (new; outputs that only write down what they are told): the first output that can play is taken, one that does not load or cannot play gives way, fades in and out, pauses at silence, a theme change fades out before the new source starts, and an output loaded late gets the current state. The stream itself is tested in tick-tock-themes.
- **Needs tick-tock-themes' `LoopSound` (its PR `sound-loops`) to take the new way; merge that one first.** Without it this still works, as before, through Qt's media player (the stream output then does not load and gives way).
- Not checked: listening on real speakers (the harness compares the null sink's recording with the file sample for sample instead); a real plasmashell session (the harness plays the player alone).
- Open points: none. Interface needs: tick-tock-themes, `LoopSound` (above).
