# Brazos Boneyard • First Watch

This branch is a playable development checkpoint. Use Godot 4.6 stable with Forward+ and run the project in `src`. Choose New Game from the title screen. E advances the scene or interacts, WASD moves, and Tab opens the TX-77 after registration. The campaign uses its own first-watch save.

The opening covers treatment, Mara’s report, registration, six crew leads, camp salvage, repairs and the first dawn. Try the experimental breath prompt with `godot --path src -- --first-watch=field`. The eight earlier-baseline research reports have been preserved in the [development history archive](../HISTORY_ARCHIVE.md). They describe evidence and proposed experiments, not human playtest results or current acceptance.

## Handoff

A scripted playthrough reached all six conversations, repairs, saving and loading, and day four. Walking checks passed for 138 opening routes, 36 after dawn and 36 after both workshops were built. These were development probes outside the test suite.

Before merging, regenerate the renderer evidence with the repository tools and rerun verification. The existing evidence check reports stale frames. Check the very dark compatibility renderer separately. Voice and Foley production, comparison of alternate presentations, controller coverage and final visual review remain open. The current game uses captions and placeholder feedback.
