# Demo Recorder — optional development fixture
Exact MIT upstream six scripts, v0.2.1 source e2a342167bdf783df47413f49b0c05707df20c40. Native synthetic record/replay passed 48/48 exact checks with action correction disabled. Keep it outside game runtime exports.

To install into a **disposable copy** of the Godot project only:
```bash
touch /path/to/scratch-project/.lone-star-recorder-disposable
python tools/qa/demo_recorder/stage.py tools/qa/demo_recorder/vendor /path/to/scratch-project
```
No player-save modifications or automatic capture; the recorder is opt-in for local native replay. Actual campaign acceptance requires a trusted scene watch and zero corrective actions.
