# Terrain playbook

How the land round the Brazos Boneyard was made, and how to make the rest of the map match it. The owner approved this look after rejecting two others: red mesas ("looks like Utah") and stepped limestone hills ("a stack of pancakes").

Working example: `src/world/yard_mesas.gd` (shape), `yard_mesa.gdshader` (surface), `yard_wilds.gd` (rock, brush, junk), `yard_stands.gd` (stand-ins).

## The look

- Central Texas: low, long, rounded hills that run into each other. Cream and grey limestone, tan soil, cured yellow grass.
- Dusty and yellow overall. No red rock, no flat-topped buttes, no tall cliffs.
- Rock shows in patches. Grass and soil cover most of a hill.
- Plants: cedar and oak on slopes, mesquite and creosote on the flats, prickly pear in clumps.

## Order of work

1. **Mark what must stay clear.** Roads, rails, enemy lanes, doors, building plots, towns. Do this before placing a hill.
2. **Place hills as overlapping ovals.** Vary length, width, heading and height. Neighbours should overlap, so no hill reads as a separate disc. Add a few low rises (2 to 4 m) close in.
3. **Round them.** The profile is `(1 - u²)^1.7`: round crest, long foot. Low rises use a power of 2.4 so they fade into the flat.
4. **Bend the outline.** Shift each sample by broad noise (about 17 m) before measuring the ovals.
5. **Cut draws.** Narrow bands of a second noise lower the slope by up to 30%, deepest halfway down and gone at the crest and foot.
6. **Break in a few ledges.** Up to three shelf heights, each tilted and warped, and masked by noise so each shows on only part of a hill. This is the step that turns into pancakes when overdone.
7. **Paint by steepness.** Gentle ground gets the same soil shader as the flat beside it, with grass fading in by height. Rock appears only on steep faces.
8. **Drop rock below the ledges.** Find steep spots, then move each stone 1.5 to 11 m downhill. Many small, few large.
9. **Plant in clumps.** Use noise for density. Keep plants off steep faces.
10. **Add what people left.** Heaps by fences and tracks: tyres, barrels, sheet metal, crates.
11. **Finish the distance.** Continue the ground to the horizon with faint hills behind.

## Numbers that worked

| Thing | Value |
| --- | --- |
| Height grid | 2.5 m |
| Hill height | 6 to 22 m |
| Hill half-length | 13 to 58 m |
| Ledge thickness | 1.0, 1.5, 2.1 m |
| Hem sunk under the soil | 0.35 m |
| Drawn in | 6 pieces, plants and junk in cells |

## Mistakes already made

- Same ledge heights all the way round a hill: pancakes.
- Level colour bands in the shader: pancakes again, even on a smooth hill.
- One mesh per hill: discs standing on a table.
- Red or orange rock: Utah.
- A different soil colour on the hill than on the flat: a visible outline at the foot.
- Hills placed before checking lanes: one blocked a raid route, one buried the town and one closed the I-35 road.

## Using it elsewhere

The Boneyard code is fixed to its own yard: hill list, grid corner, raid lanes and a depot-relative ground height. To reuse it, first move those into data for each area. Do not copy the file per zone.

For land the corridor already streams, add the same steps to its height source, not a second mesh on top. That code is Codex's, so agree on it in issue #1 first.

Change per region, keeping the method:

- **Temple and the Boneyard:** as built.
- **North toward Waco and Dallas:** lower and flatter, blackland soil, more grass, little rock.
- **South and west toward Austin:** higher hills, more limestone, more cedar.

These regional notes are proposals. Nothing outside the Boneyard has been built this way yet.

## Before calling it done

- Look at it from above, from eye height, from the foot of a hill and along each road.
- Compare with photographs of the real place.
- Run `src/tests/run_all.gd`; it covers raids, navigation and road access.
- Drive every road that touches the new land.
- Measure frame rate on a real graphics card. This has not been done for the Boneyard.
