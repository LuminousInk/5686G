# Outdoor equipment rehearsal

This optional lab host places an equipped watch in an already loaded, disposable world. The existing player, lighting, streamed terrain, collision bodies, save logic and camera remain under owner control. Guards use their armed breathing loop and distance schedule. They hold fire and stay out of the session target list. The host creates no persistent NPCs.

## Inputs

Keep the plan, equipment, references, images and measurements outside Git. Use the same private source variables as [the lab](README.md) and the [encounter](clash.md). Pass the absolute plan path and a separately trusted SHA-256. The plan has six fields.

| Field | Meaning |
| --- | --- |
| `format` | `mutant-lab-outposts-1` |
| `sector` | Exact loaded sector ID and zone file stem |
| `zone_sha256` | Digest of that revision of the sector JSON |
| `encounter` | Existing private encounter reference with `path` and `sha256`, including armed idle and fall evidence |
| `posts` | One ordered row per existing loadout |
| `routes` | Approved protected paths as polylines of world XZ points, compared with the current host data |

A post has exactly `anchor`, `role`, `loadout`, `offset`, `facing` and `range`. Use the existing permanent object's `instance_id`, the case-sensitive wearer label and its loadout digest. Two guards may use the same permanent landmark. Each wearer and equipment record occurs once. Pickups, salvage and editable building pieces cannot serve as anchors.

`offset` is a horizontal displacement from the anchor on world X and Z in metres. `facing` is a nonzero world XZ vector. `range` places a test sightline point along that direction, 4 to 15 metres away. It never moves the player or changes weapon reach. Supply only the approved additional layer parents. They must share the session's World3D. Direct children of those parents and of the streamed sector form the anchor index. Ambiguous identities invalidate it.

## Run from an isolated host

Stage any optional owner layers using their own validation and source pins first. Use a fresh user directory, the real game scene and a physics boundary after sector construction. The caller owns the following variables. `game` is the existing session, `parents` is an array of approved layer roots and `routes` is the live protected route list. The source-only lab has no dependency on an unmerged layer or a production autoload.

```gdscript
const Witness = preload("res://tests/mutant_lab/post_witness.gd")
const Watch = preload("res://tests/mutant_lab/outdoor_watch.gd")

var watch := Watch.new()

func exercise(game, path, pin, parents, routes) -> bool:
    var proof := Witness.new()
    if not await proof.run(game, path, pin, parents, routes):
        return false
    return watch.deploy(game, path, pin, parents, routes)
```

While deployed, call `watch.step()` once per physics tick at 60 Hz. A pause or modal freezes the watch. A missing sector, changed anchor or invalid pose closes the group. Log `watch.issue` on failure and stop stepping. Call `watch.close()` before freeing the session, unloading the owner layers or changing sectors. The host should never reuse the loaded scene as a player's actual save.

## Placement acceptance

- Check the first physical surface from 48 metres overhead at the actor, the sightline mark and a 7 by 15 grid over each full landing reservation. Accept only the session terrain or its original depot floor. A short local ray alone can accept a position inside a one-sided rock mesh.
- Require one common surface per landing area, height agreement within 2 mm, level normals and clear headroom. Reject roads, collisions, overlapping reservations and protected route segments crossing the expanded oriented box. Keep the glTF visual front on +Z.
- Trace the sightline in both directions before deployment and from the player's test eye to the actual capsule afterward. Inspect real rendered views as well. Physics does not see every decorative mesh.
- The native witness checks the equipped pose, quiet timing, two-way placement proof, negative controls and teardown. Its stale-anchor control changes only a private expected transform. It never moves an owner object or consumes a pickup.
- For a composed route, repeat the owner's walking, salvage, buggy reentry and restore checks. Compare access surface rays and persistent landmarks. Allow the owner's normal removal of the collected salvage. Record whether actors were present during driving separately.

This is outdoor-only sampling. A roof or overhang is intentionally outside the supported case. Revalidate after changing any anchor, route, equipment geometry or action envelope. A passing probe cannot grant distribution rights or authorize owner integration.
