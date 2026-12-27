# Godot 4.6 corridor rendering and persistence

## In game

At Brazos Boneyard press B, then 6 to select the boxcar gate. It takes 11 × 3 cells and costs 24 metal scrap, four wood scrap, two circuitry and two rubber. Use E on the gate to slide its panels. Closing checks for obstruction. The optional mounted model must include LeafLeft and LeafRight under its root.

Open the Field Pad with Tab. In Settings, Enter toggles between FSR 2 Quality at 70% linear scale and native TAA. The HUD stays at output resolution. The preference lives in user://graphics.cfg, independent of campaign saves. The fixed QA cameras select Quality for repeatable captures. Half-size SSR is a project setting.

In Resources, choose a resource with the arrow keys and press R to drop one unit at a loaded POI. Aim at it and interact to recover it. Non-resource items stay in inventory.

## Streaming and saves

The sector worker reads JSON and loads any mounted PackedScene resources. The main thread attaches one pending object, then prepares the next if time remains. Sector roots own their collision, probes, and static interior instances. Terrain3D lattice generation and road chunks still use their own synchronous path. The publication timer covers main-thread sector processing, including the two listeners. It does not include deferred deletion, the distance scan or the separate terrain path.

SaveManager holds a sparse sector → instance → change index. Loot, unique deaths, open entrances and remaining drops use runtime.sector_deltas. Drop positions are sector-local metres. Other changes need only a kind. The v1 buildings, looted and vehicle fields remain canonical on disk for the global yard and the single buggy. They populate the same in-memory index at save and restore. A parked vehicle freezes outside the terrain streaming radius. Legacy salvaged IDs migrate on encounter. Keep authored instance IDs stable across art swaps. Never use a transient node name as an ID.

Each ordinary feral nest member has a stable per-sector killed key: a partial clear reloads only the surviving member slots, and fully cleared nests do not respawn or pay XP again after streaming or save/load. The named Paluxy apex retains its existing stable death key. Mutable structures, actors and LS proxies keep separate nodes. Prairie, reed, small scree and sleeper batches belong to their road chunk.

## Static room preparation

The lighting anchors load these editable greybox scenes under res://interiors/.

| Room | File |
|---|---|
| Vault 25 | vault25_door.tscn |
| Fort Hood-Waco bunkers | blast_bunker.tscn |
| Round Rock store | mart_shell.tscn |
| Dealey corporate vault | corporate_vault.tscn |
| Poseidon refinery | reactor_control.tscn |

Use the corresponding sector object's local frame. Author only permanent shell geometry in these scenes. Generate lightmap UV2 in the Godot 4.6 importer, mark shell meshes GI Static and keep the shell closed to block directional shadows. Leave dynamic switches, CRTs and handheld lights outside the bake. The runtime installs box-projected interior reflection probes even while rooms are placeholders. A probe controls sky reflections and ambient contribution. It cannot shadow direct sun through a missing roof.

With a saved shell open in the Forward+ editor, run res://interiors/prepare_room.gd. The script validates UV2, configures a non-directional interior LightmapGI with four diffuse bounces and a 2048 atlas limit, and selects OIDN for that editor session. Configure the external OIDN 2.3 executable in Editor Settings. Run Bake Lightmaps from the 3D toolbar and save the scene with its light data. Godot 4.6 does not expose LightmapGI.bake to GDScript. Keep the lightmap and static mesh paths together under the room scene. The sector worker picks up the scene automatically.

The depot retains its existing baked indirect atlases and physical camera exposure. Sky3D uses a separate practical exposure profile for outdoor travel and streamed rooms. Existing biome fog and particles remain live.
