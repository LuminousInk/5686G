# Lone Star cast

The game uses the packed files in `src/afterstorm/cast`. The recipes here are
optional. They keep the full-resolution source bitmaps and FBX files outside
the checkout. An installed cast does not need Blender, Python or a connection.

## Credits and rights

The 25 human skins and the recorded base performances are adaptations from
[Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox/tree/0943055db6ec570bcef9f2c8b41c9e5467c808f9).
Copyright © 2020 Microsoft. Source and derivatives are distributed under the
[MIT license](LICENSE.md). Keep that notice with the characters and motion
libraries. The runtime copy is `src/afterstorm/cast/Rocketbox-LICENSE.txt`.
The source map in `sources.json` records each performer, relative input path,
byte length and Git blob ID. The licensed inputs include the base gestures
and gait clips. No external kit files are needed under `src/archive`.

The six local animal designs, muscle envelopes, rigs, movements, props, wear
maps, facial control and contact solves were authored for this game. The game
also supplies the Signalman from its workshop. The legacy save key
`deathclaw` resolves to an original striped four-legged cat called Longtooth.
Procedural wildlife uses no external meshes or texture sheets.

## Build

Use a separate virtual environment with Python 3.12, curl, Blender 4.3.2 and
Godot 4.6 stable on the path. Keep the existing `.glb.import` files to preserve
resource UIDs. From the repository root run

```sh
python -m pip install -r tools/afterstorm/cast/requirements.txt
bash tools/afterstorm/cast/build.sh /path/to/external/cast-cache
```

The first run downloads the files in the manifest. Allow about 3 GiB for
source and intermediates. A later run checks every cached input. Blender
keeps existing unpacked arrays, so switch to an empty working directory
when changing the import transforms or source manifest. The last stage
imports the updated meshes and runs the numerical checks.

For a wildlife-only rebuild use

```sh
python tools/afterstorm/cast/fauna.py src/afterstorm/cast
python tools/afterstorm/cast/audit.py src/afterstorm/cast content/enemies/enemies.json
godot --headless --path src --import
```

## Recorded dialogue

The optional timing pass reads existing local voice recordings. Use FFmpeg
on the path and an isolated Python 3.12 environment. The generated table
contains the exact dialogue keys and the end time of each sound in hundredths
of a second. PocketSphinx, its dictionary and acoustic model are build tools
and are not included in the game.

```sh
python -m pip install pocketsphinx==5.0.4
python tools/afterstorm/cast/align_speech.py
```

Each recording gets two alignment passes against its own written line. A
new decoder per take prevents adaptation to a different speaker. Pronounced
names and numbers live in the recipe. Regenerate after replacing a recording
or changing its text. The runtime checks the exact words, the number of
level samples and the analysis rate. A mismatch falls back to the written
mouth shapes with pause timing from the available levels. These are estimated
phonetic boundaries. Listen to revised lines while inspecting the face.

For gameplay validation on a clean install use

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path src --script res://tests/afterstorm_motion.gd
```

The runtime test uses actual Jolt contacts, the yard, both principal
conversations, synthetic speech levels, an unloaded speaker, the live enemy
roster, a scheduled pedestrian, a rifle burst, a foundry worker's two-handed
ground strike and the normal barrel throw, interception and charge assertions.
It checks contact and evasion against a lunge at the yard's central floor
seam, sampling the final hands and feet before the active pose resets.
The numerical audit reads
the emitted glTF transforms back independently. It samples 121 positions per
stride and requires planted feet on straight, level paths to stay within
10 mm of their contact point. It verifies the release point of the Dragoon's
barb. Slopes, emergency turns, blends and physics reactions can add movement
in live play.

## Runtime conventions

* The game first tries each original archive path and explicit override.
  `company.gd` fills a missing slot. Keep the archive optional.
* A local model faces positive Z. The hostile's existing visual root turns
  that to negative Z. Sizes use metres. Collision and travel remain owned by
  the game. Playback rate follows ground travel.
* `m.res` and `f.res` are shared AnimationLibrary resources. `unpack.py`
  preserves FBX bind axes. `rig.py` changes coordinates and establishes the
  standard pelvis and shoulder chains used by the powered ragdoll.
  `motion.py` removes duplicate root movement and reduces redundant keys.
  `combat.py` locks both wrists to a shared rigid receiver, plants the shoes
  in a staggered stance and reaches under Gandy's barrel. At runtime
  `sight.gd` rotates the chest with both hands to line up the rifle and
  transfers each shot's recoil to the shoulder.
* `expression.gd` turns toward the listener, blinks and animates the jaw,
  lips and tongue. Call `Company.voice` with the actor, line, normalized
  audio levels, their rate in Hz and the playing AudioStreamPlayer3D.
  The last two arguments default to 50 Hz and no player for silent tests.
  `voice.gd` follows the mixer, including under render stalls.
  `articulation.gd` reads phonetic timing. `acting.gd` adds eye, brow, mouth
  and posture changes through Ticket and the Dealer's longer pauses.
  Use `Company.stop_voice` at interruption.
* `turn.gd` plants the speaker's shoes. `listeners.gd` samples shelter, reacts
  to local events after sound travel time and lets wet clothing dry gradually.
* `limb.gd` solves both the foot plants in conversation and the hostile
  reach in `lunge.gd`. The latter follows the current collision arc.
  It keeps the last flight pose when a hit starts the landing early.
* `detail.gd` uses the imported mesh levels of detail. The nearest actors
  use the original bias. Farther away it steps down to 0.52, preserving
  the same bones, shadows, gear, sight lines and collision shapes.
* `stock.py` and `pelt.py` fuse muscle envelopes and transfer four joint
  weights per skin vertex. `vermin.py` builds the contrasting articulated
  shell anatomy. `gait.py` solves all ankle targets and keys attacks to the
  controller windups. `sinew.gd` settles the spine on the sampled ground and
  distributes attack tells through the neck and forelegs.
* The gait scales in `audit.py` and clip travel and winding times in
  `gait.py` correspond to the authored creature sizes and attack ticks.
  Recheck both when changing any of those quantities.
