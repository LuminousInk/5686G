# Corridor room shells

These five editable PackedScenes occupy six sector anchors. The two Fort Hood-Waco bunkers share one scene. Each room has static box meshes with separate padded UV2 charts, solid Jolt slabs, a named threshold, a ramp, static work lights and a non-directional LightmapGI. The two bunkers, market, Vault 25 and corporate vault use nondirectional low-quality editor bakes. The Mission infirmary has its own bake. The refinery control room uses runtime lights.

| File under res://interiors | Resolver anchor | Local slab height | Ramp run |
|---|---|---:|---:|
| vault25_door.tscn | landmark.vault25_door | 1.20 m | 6 m |
| blast_bunker.tscn | landmark.blast_bunker | 3.15 m | 13 m |
| mart_shell.tscn | landmark.mart_shell | 3.20 m | 19 m |
| corporate_vault.tscn | landmark.corporate_vault | 5.25 m | 17 m |
| reactor_control.tscn | prop.reactor_control | 1.93 m | 9 m |

The slabs and ramps fit the existing terrain. Their entrances face local +Z. The corporate vault entrance sits 5.5 m east of center to clear CALIX. Recheck the ramp approaches if the heightmap or POI transforms change. Keep a minimum of 2 m headroom along each route.

The sector loader mounts an approach marker named Room_ followed by the resolver instance ID. The four furnished shells start loading within 110 m of a threshold and attach within 58 m. The control room loads with the refinery to preserve the exterior plant assembly. The shell adjusts its probe to the slab height, keeps opened doors separate, and fits the original interaction bodies to the thresholds. Only the blocking bunker massing placeholder is hidden. Supermarket aisles, the cart, pickups, Odessa and reactor controls keep their existing identities. No swappable actor, drop or quest item belongs to a static bake.

For lighting preparation follow [Garden](GARDEN.md). Keep the EXR import metadata and LightmapGIData resource together when replacing a bake. Save the bake alongside its scene. Before replacing anchor meshes inspect the mounting frame and entry direction. A future full bunker GLB must have an open entrance and matching collision instead of an enclosing massing box.

## Poseidon refinery

The optional RefinerySkyline node under reactor_control.tscn enhances existing unresolved Poseidon bodies. Its enabled flag can be disabled in the scene before loading. Five split factory bays, three rear flare stacks, one pipe gantry, five tank anchors and twenty paired pumpjack assemblies remain independent. Each batch belongs to its own VisualRoot. Bodies with mounted art bypass this fallback, and unloading the sector releases the decoration. The skyline is constructed at runtime outside the static room bake. Existing brick textures are sampled in world space.

The clearance from the reactor-control ramp to its nearest tank and factory bay remains open. The static work lights belong to the shell only. The illuminated rim sign is a separate exterior label on the water-tower frame.
