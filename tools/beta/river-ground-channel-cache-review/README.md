# Review receipt: reuse river-channel value during terrain sampling

**Native isolated semantic and operation-count proof: PASS.** Clean candidate against owner commit 83362f4fa230506856f134257d9965100212a708; only `src/world/relief.gd` changes. Godot 4.6.stable.official.89cea1439.

Original exact Git blob `63f5ff828e61706f3c81798c0ecfe91936cf4c06`, SHA256 `93b80236ceb6831afa7aaeb7bfdbe8c48bedd12812a909b99f780847889e8b73`. Clean candidate SHA256 `67f7c0fd2ddc52911ba4d488fa38fef12fd13a92ce2b2232b92f13893f133af9`. Independently diffed: within `ground()`'s existing river branch, compute `var channel_z := channel(x,river)` once; replace the two repeated occurrences of `channel(x,river)` in distance and pool calculations with that local float. No other source changes, no mutable cache, threads, scheduling, mesh, materials or collision edits.

Native A/B harness SHA256 `59951a16f85593782bc3c997209e8499a6abe0ea015af63f7e9a0b445d59b6c0`; instrumented A `9785a1b2842737769a01e620ff51d2fc34d3fa97d4c18de21189dfcf2a5abfea`, B `3d7bbce3287196104d2225d0646737db1ed69af7e2c554911f5fcb4768846daa`. Both instrumented copies differ from respective clean source only by one counter declaration and one increment inside channel(). Current owner exact input Git blobs independently verified: terrain DEM 18f581ec44a2a993ab6411c98682b64225d4e5ec; city atlas 22e6ee16c05b0247e44c484d82e7df9ee0eb8fa5; corridor plan f66f8c197681cdc392b74da880a8d65a3bdd0fe8.

Actual native log SHA256 `9e65e272508e3241d7928206692e20a85897e54965c211f85d7d9a93fa22ed81`. 393216 finite terrain lattice points at six exact source-defined crossing tiles (65536 points/tile, 8 m spacing). Paired Float64 ground bytes and Float32 projected height bytes all exact; no timing measurement.

| Tile | A channel calls | B channel calls | byte parity |
| --- | ---: | ---: | --- |
| [-1,2] | 3784 | 1892 | both exact |
| [0,2] | 5896 | 2948 | both exact |
| [-1,-2] | 1464 | 488 | both exact |
| [-1,-1] | 6588 | 2196 | both exact |
| [0,-2] | 1152 | 384 | both exact |
| [0,-1] | 5184 | 1728 | both exact |
| Total | 24068 | 9636 | 393216/393216 |

Exactly 14432 fewer channel calls (approximately 59.96% reduction in this branch), equivalent to 28864 fewer same-input sine evaluations. These are operation counts from the native harness, not wall-time, frame-time, physical phone, renderer, or general FPS measurements. Float32 projection is the native packed array analogue of terrain height input, not Terrain3D image/mesh/render output. No global performance claim.

**Final integration:** current existing `src/tests/highway_drive.gd` Git blob d8373bc55bd34560c5e6931a9d434fa461f49ae9 is appropriate: drives from depot, validates streamed tile/road heights against exact relief source at stations, both crossing/pools and three hollows, pavement collision, terrain origin/chunk bound and route invariants. Run existing Gate7/full verification on the clean review patch; no added standalone production suite needed. Review-only patch candidate; no owner merge, runtime modification, rendering or additional native run performed by independent reviewer.
