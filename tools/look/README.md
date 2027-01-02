# The looks

A near-photoreal pass, one place at a time: the Fort Worth Stockyards gate, held by the Syndicate, the New Austin Capitol, held by the Rangers, Mission San José, kept by the Order of the Ashen Rose, Dealey Crater, the Ironhide Horde's foundry, Nuk-ee's Atomic Travel Plaza, the road gang's war-rig yard, the RobCo arena, where the Horde casts iron and builds its rigs, Waco Bridge, where the Brotherhood inspects the road, Connally field, its air base, Belton Dam, a dry wall with ghouls in the weir, Poseidon refinery, the Ordo Machina's cathedral, Comanche Peak, two dead reactors that still breathe, the Paluxy canyon, where something hunts, the Circuit of the Americas, where the road gang holds its death race, Gruene Hall, half under the crimson vines, Inner Space Cavern, a show cave that became a shelter and then a den, and Carswell, a bomber base whose runway ends in glass. Every map here is drawn by the scripts in this folder. Nothing is downloaded, and no model that stood there is moved or changed. The raider stronghold round the gate is added on top.

| File | What it makes |
| --- | --- |
| `photo_materials.py <out> 2048` | brick, plaster, iron, asphalt, earth, timber, granite and limestone: colour + height, normal + roughness + cover |
| `pack.py <out>` | the webp files the game ships, 2K for desktop and 1K for phones |
| `open_sky.py <out.webp> 6144 foul` | the sky: dusty air, a low sun and heavy cloud, traced once (numba; about two minutes). `late` is the same hour with blue showing through, and `front` is the clean steel light behind a cold front. Without either, a clear dry afternoon |
| `scrap.py <scrap.glb>` | the Syndicate's pieces: barricades, lookouts, wire, skulls, cages, tyres, drums |
| `scrap.py <fort.glb> fort` | the Rangers' pieces: sandbag walls, watch posts, road barriers, flags, tents, graves, a mast |
| `scrap.py <convent.glb> convent` | the Order's pieces: fitted stone walls, cots, awnings, banners, candles, and Mother Superia |
| `scrap.py <horde.glb> horde` | the Horde's pieces: plate walls, furnace mouths, ladles, slag, hoists, totems, the guards and the Overlord |
| `scrap.py <road.glb> road` | the road gang's pieces: fuel pumps, the beaver, canopies, rigs, motors, the arena's stands and tyre walls, shop fronts, and Cutter Rawls |
| `dome.py <dome.glb>` | the RobCo arena: broken stands by height, blast furnaces, war rigs, rig bays, the sign, the scoreboard, the fallen show robot, roof ribs and slabs |
| `mart.py <mart.glb>` | the Super-Duper Mart: storefront, parking deck, roof with a corner down, shelves, tills, coolers, the roadside sign |
| `fab.py <fab.glb>` | the Wattz Mega-Fab: the factory, the executive dome, loading bays, billboard, gatehouse, the heap of taken things, and the staff |
| `river.py <river.glb>` | the River Walk: the street sides of the terraces by height, the ribbed tower, a tour barge, heaps of carts, paper flags, barricades |
| `rooms.py <rooms.glb>` | four rooms you walk into: the vault at Dealey Crater (cage, deposit boxes, money, counting table, tiled floor) and the control room at Poseidon (desks, switchboard, plant board, pipes, shrine, iron floor), and the two shelters at Connally (bunks, lockers, rifle racks, map table; medicine cabinets and ward screens) |
| `stops.py <stops.glb>` | the small stops along the open road: filling station, trading post, rest shelter, four billboards, and their pumps, tables, fences, price signs and drums |
| `span.py <span.glb>` | Waco Bridge: riveted truss bays, rails, piers, guard houses, blast walls, the inspection gantry, the paladin, a carrier, the listening mast |
| `airbase.py <airbase.glb>` | Connally field: ribbed hangars, the radar, the carrier, a field car, a suit on its stand, a dead transport aircraft, a fuel trailer |
| `dam.py <dam.glb>` | Belton Dam: four blocks of one poured wall, the weir, gates and footbridge, the pump room, a riveted main, loose rock, a boat, driftwood, beds and wired charges |
| `plant.py <plant.glb>` | Poseidon: five halls with their towers, spheres and stacks, three flares, the catwalk, pumpjacks and beams, tanks, a tanker, an engine altar, hangings, mains and High Priestess Odessa |
| `reactor.py <reactor.glb>` | Comanche Peak: cooling towers, containments, the reservoir's edge and water, a pylon, a transformer, fuel casks, palisade fence, the gate board |
| `canyon.py <canyon.glb>` | Paluxy: fourteen chalk cliffs, each the size of the shelf it stands for, fallen blocks, dead cedar, ribs, a nest, a crashed transport |
| `race.py <race.glb>` | The circuit: four grandstands with their crowd, start gantry, gateway, pits, race control, tally board, barriers, lamps, flags, jump, tyre stacks |
| `hall.py <hall.glb>` | Gruene: the dance hall, its floor, crimson vines standing and running, strings of bulbs, pilgrims' wagons, a piano |
| `cave.py <cave.glb>` | The cavern: two limestone masses, the ceiling between them, stalagmites, the shelter's portal and blast door, bunks, fungus, the ghouls' bedding, sign, ticket hut |
| `bomber.py <bomber.glb>` | Carswell: four lengths of glassed crater rim, melted ground, a bomber on its nose, a wing, a hangar ruin, a bomb on its cart, heaved runway, the base's board |
| `things.py <props.glb>` | small things that stand about everywhere. Each is named for the size in centimetres of the plain block it is shown instead of; `place_look.gd` `unbox()` shows it up close, and the block keeps its collision and its use |
| `crude_paint.py <out.png>` | the hand-daubed signs and splashes |
| `grass.py`, `mk_grime.py <out.png>` | the plant cards and the soft noise that breaks up repeats |
| `leaves.py <out.png>` | four sprays of live oak leaves for the tree crowns |
| `shot.gd` | pictures from fixed cameras with a look off, then on (`PLACE=capitol`, `mission` or `dealey`) |

The game side is in `src/world/look`:

- `looks.gd` holds the places and lets at most one show at a time: the nearer, where two lie close together.
- `place_look.gd` does the work: light, sky, surfaces and ground.
- `gate_look.gd`, `capitol_look.gd`, `mission_look.gd`, `dealey_look.gd`, `nukees_look.gd`, `robco_look.gd`, `waco_look.gd`, `connally_look.gd`, `belton_look.gd`, `poseidon_look.gd`, `comanche_look.gd`, `paluxy_look.gd`, `cota_look.gd`, `gruene_look.gd`, `cavern_look.gd` and `carswell_look.gd` fill in the values for one place each.
- `afar` in a place's file: how far off its biggest shapes already stand in for their plain blocks, for a place its neighbour looks straight at. `outline()` raises them.
- `country_look.gd` is the open road between the places: six moods, one for each region, with its own test, `country_look.gd`. Turn it off with `lone_star/look/country=false`.
- `hewer.gd` cuts the stones beside the road finer on a worker, one mile at a time, and `rock.gdshader` is their surface. The shells you bump into stay the same, and no corner leaves them by more than 40 cm. On Low the stones keep their flat sides.
- `lift` in a place's look is how much more the sky lights the shade than it shows, on desktop only.
- `facade.gdshader` is what the cities' walls wear by day. `looks.gd` swaps it in on the cities' one material and puts `masonry.gdshader` back at night. Turn it off with `lone_star/look/cities=false`.
- `looks.gd` also keeps `fill`, 0 to 2: how much grass, leaf, shade and shadow is drawn. It follows Low, Medium and High, and comes down by itself while the frame rate stays under 38. Turn that check off with `lone_star/look/watch=false`.
- `works.gd` puts up what people have built, and `raider_gate.gd`, `ranger_fort.gd`, `ashen_mission.gd`, `iron_citadel.gd`, `war_rig_yard.gd`, `rig_pit.gd`, `bridge_guard.gd`, `connally_field.gd`, `belton_works.gd`, `poseidon_works.gd`, `comanche_works.gd`, `paluxy_works.gd`, `cota_works.gd`, `gruene_works.gd`, `cavern_works.gd` and `carswell_works.gd` say what goes where. A place can take pieces from a second kit with `also_kit`.
- `road = true` also dresses the highway ribbon (`road.gdshader`) and the stops beside it, which come in with the road and not with the place.

To add a place, copy `capitol_look.gd` and its works, and add it to the list in `looks.gd`. Turn one off with the project setting `lone_star/look/<sector> = false`.

Test: `godot --headless --path src -s res://tests/gate_look.gd`, and again with `LOOK_PLACE=capitol`, `mission`, `dealey`, `nukees`, `robco`, `waco_bridge`, `fort_hood`, `belton`, `poseidon`, `comanche_peak`, `paluxy`, `cota`, `gruene`, `cavern` and `carswell`.

If the sun in `open_sky.py` moves, change `sun_at` and `sun` in the place's script to match, or shadows will not agree with the clouds.
