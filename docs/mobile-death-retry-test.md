# Mobile death/retry regression

Exact R4 staged Android runtime. Godot 4.6 stable native Linux headless, actual touch callback route. 53 checks passed / 0 failed. One `active_ragdoll.gd` get_global_transform outside-tree diagnostic appears during no-checkpoint scene reload; reload still succeeds. Investigate before claiming a clean physical device release. No APK or signing keys in Git.

Command (isolated HOME/XDG): `godot --headless --path src --fixed-fps 30 --script tools/beta/touch_witness.gd -- --touch-controls`.

Changes: death takes UI precedence, close interrupted panels before routing F9 exactly once; native Android Back defaults to no autoquit and goes through existing Escape behavior. Back during death closes panels without silently retrying. Five real modal recovery cases, checkpoint bytes unchanged, absent checkpoint triggers real scene reload. Actual phone input not tested.
