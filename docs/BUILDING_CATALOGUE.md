# Building catalogue: Brazos Boneyard plots

Six large plots around the turntable and three small ones on the lines. Clear one, choose what it is for, and the crew raises it. It upgrades itself after a raid when the materials are there, or at once by hand. Large buildings are one per yard. A building cannot stand while its faction's rival has one standing. Pulling a building down returns half of what went into it.

All numbers live in `content/buildings/plots.json`; this page is generated from it by `tools/asset-pipeline/plot_catalogue.py`.

## For Astra: how to deliver art

The shapes in the game now are stand-ins. Drop a file in and it replaces the stand-in with no code change:

| What | File | Notes |
|---|---|---|
| Building, one per tier | `src/archive/plots/<building_id>_<tier>.glb` | Origin at plot centre on the ground, front faces +Z, metres, inside 11 x 9 m and 10 m high (small plots 4 x 4 m). Name collision meshes `-colonly`; without them the stand-in's boxes are used. |
| Flag | `src/archive/plots/flags/<faction_id>.png` | 3:2, at least 768 x 512. Flown on every building and shown in the build menu. |
| Guard | `src/archive/plots/guards/<faction_id>.glb` | Clips named `idle` and `attack`. |

Phone budget per tier-3 building: about 25k triangles, two materials, 2K textures. Tier 2 keeps tier 1 recognisable and tier 3 keeps both. Mood: stacked containers, outside stairs, patched signs and working clutter, as in the two reference pictures. Do not trace those pictures; they belong to their artists.

## Flags

| Faction | Rival | Flag |
|---|---|---|
| Asphalt Comanches (`chrome`) | Texas Rangers | Black road flag, burnt-orange spiked wheel split by a white lightning bolt. Tyre-tread border. No feathers, headdresses or tribal patterns. |
| Texas Brotherhood (`brotherhood`) | none | Slate field, steel shield, single brass Texas star. An own design for this chapter: do not copy the published winged-sword emblem. |
| Ordo Machina (`ordo`) | Wattz (no buildings yet) | Oil-dark crimson, brass valve wheel with a flame at the hub. Stencilled hymn numbers along the hoist. |
| Half-Life Syndicate (`ledger`) | Order of the Ashen Rose | Bottle green and black, a coin half eaten away, three dots for the three families. Buzzing green neon edge. |
| Texas Rangers (`rangers`) | Asphalt Comanches | Navy field, bone star inside a peso ring, one red bar at the foot. Sun-faded canvas. |
| Eden (`eden`) | none | Undyed cotton, one crimson leaf on a green stem. Hand-stitched edge. |
| Order of the Ashen Rose (`rose`) | Half-Life Syndicate | Ash-white field, charcoal cross, dark red rose at the crossing. Singed lower edge. |
| Brazos Boneyard (`yard`) | none | Rail brown, amber locomotive wheel on a rail. The yard's own mark, for anything no faction owns. |

## Asphalt Comanches

### War-Rig Garage (`war_rig_garage`)

Road crews strip, plate and tune your truck. Low and wide, drive-through front. Tyres, chains, orange spray paint, a bent highway sign as the shop board.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Chop shop | 35 metal, 15 wood, 2 circuitry, 5 rubber | truck hull +30 | One black container and a tyre-walled bay under a stretched tarp. |
| 2. Rig bay | 60 metal, 20 wood, 5 circuitry, 10 rubber | truck hull +60; truck gun damage +6 | Second bay with a chain hoist, exhaust-pipe fence and a painted ramp. |
| 3. Thunder garage | 95 metal, 25 wood, 9 circuitry, 16 rubber | truck hull +100; truck gun damage +12 | Raised cab-over office, flame stacks and a truck nose bolted over the door. |

### Steel Scrap Shelter (`scrap_shelter`)

Salvage runners drop a share of every haul here. Open-fronted, everything stacked by metal. Orange crane arm is the landmark.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Lean-to | 20 metal, 20 wood, 2 rubber | each raid held: +10 metal, +2 rubber | Corrugated lean-to over a sorted scrap heap. |
| 2. Scrap hall | 45 metal, 30 wood, 2 circuitry, 4 rubber | each raid held: +18 metal, +4 rubber | Closed hall, magnet crane and a weigh-in window. |
| 3. Breaker's yard | 75 metal, 40 wood, 6 circuitry, 6 rubber | each raid held: +28 metal, +6 rubber, +1 circuitry | Shredder tower with a chute into stacked bales. |

## Texas Brotherhood

### Power Armour Workshop (`power_armour_works`)

Frames, seals and plate fitted to your measure. Heavy, symmetrical, bolted steel over concrete. Cold white work lights.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Fitting bay | 45 metal, 10 wood, 5 circuitry, 3 rubber | 1 less damage per hit | Concrete-grey bunker front with one lit armour gantry. |
| 2. Frame shop | 70 metal, 15 wood, 10 circuitry, 5 rubber | 2 less damage per hit; max HP +10 | Second gantry, overhead rail and a coolant tank. |
| 3. Paladin forge | 110 metal, 20 wood, 18 circuitry, 8 rubber | 3 less damage per hit; max HP +25 | Armoured blast door, roof exhaust and a star in brass. |

### Knight and Paladin Barracks (`knights_barracks`)

Knights stand your lines whenever a raid comes. Quonset roof, straight lines, everything numbered.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Bunk room | 40 metal, 25 wood, 2 circuitry, 2 rubber | 1 knight (9 damage, 24 m) | Half-buried bunkhouse behind sandbags. |
| 2. Knights' barracks | 70 metal, 40 wood, 6 circuitry, 4 rubber | 2 knights (11 damage, 26 m) | Second wing, weapons rack and a parade mast. |
| 3. Paladin hall | 115 metal, 55 wood, 14 circuitry, 6 rubber | 3 paladins (15 damage, 28 m) | Watch room on the roof with armoured shutters. |

## Ordo Machina

### Energy Weapons Workshop (`energy_works`)

Clerics retune your guns and bless the cells. Half chapel, half switch room. Tall gable, brass and oil-dark red, blue-white coil light.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Bench shrine | 30 metal, 10 wood, 8 circuitry, 2 rubber | weapon damage +2 | Red-draped bench under a brass coil. |
| 2. Coil house | 50 metal, 15 wood, 16 circuitry, 4 rubber | weapon damage +4; shots cost 1 less AP | Glass-fronted coil house with a cell-charging rack. |
| 3. Lance chapel | 80 metal, 20 wood, 28 circuitry, 6 rubber | weapon damage +7; shots cost 1 less AP | Twin discharge spires over a round window. |

### Turret Control Centre (`turret_control`)

A choir of relays aims every turret in the yard. Vertical and wired. The mast is the landmark; cables run down to a brass console.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Relay hut | 30 metal, 10 wood, 10 circuitry, 2 rubber | turret damage +4; turret range +2 m | Hut of humming relays with one dish. |
| 2. Fire control | 50 metal, 15 wood, 20 circuitry, 4 rubber | turret damage +8; turret range +4 m | Second storey, screen wall and a sweeping antenna. |
| 3. Machine choir | 85 metal, 20 wood, 34 circuitry, 6 rubber | turret damage +14; turret range +7 m | Lattice mast with four dishes and a red beacon. |

## Half-Life Syndicate

### Trading Post (`trading_post`)

The families buy, sell and skim. You get a cut. Stacked containers like the two reference pictures: outside stairs, awnings, road signs, laundry, green neon.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Stall | 20 metal, 30 wood, 1 circuitry, 1 rubber | prices better by 1 caps; each raid held: +15 caps | Green awning on a cut-open container. |
| 2. Exchange | 40 metal, 45 wood, 4 circuitry, 2 rubber | prices better by 2 caps; each raid held: +28 caps | Upper sales floor, stairs and a neon coin. |
| 3. Night market | 65 metal, 65 wood, 10 circuitry, 4 rubber | prices better by 3 caps; each raid held: +45 caps | Third box on stilts, string lights and a cage till. |

### Mercenary Quarters (`mercenary_quarters`)

Hired guns. They turn out only if you can pay. Saloon with gun ports. Shabby, busy, green bulbs, a chalkboard of wages.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Flophouse | 25 metal, 30 wood, 1 circuitry, 1 rubber | 2 hired guns (7 damage, 22 m), 10 caps a raid | Two bunks, a bar and a price list. |
| 2. Gun hall | 45 metal, 45 wood, 4 circuitry, 3 rubber | 3 hired guns (9 damage, 24 m), 18 caps a raid | Balcony, ammo cage and a boxing ring. |
| 3. Company house | 75 metal, 60 wood, 9 circuitry, 5 rubber | 4 contractors (12 damage, 24 m), 28 caps a raid | Rooftop bar behind steel plate. |

## Texas Rangers

### Ranger Station (`ranger_station`)

Marksmen with long rifles watch the approaches. Frontier law office: timber, limestone, tin roof, star over the door.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Outpost | 25 metal, 40 wood, 1 circuitry, 1 rubber | 1 ranger (24 damage, 38 m) | Timber hut and porch with a notice board. |
| 2. Station house | 45 metal, 65 wood, 4 circuitry, 2 rubber | reload quicker (2); 1 ranger (34 damage, 42 m) | Stone foot, cells and a radio aerial. |
| 3. Company station | 75 metal, 95 wood, 9 circuitry, 4 rubber | reload quicker (4); 2 rangers (38 damage, 46 m) | Timber lookout tower with a peaked roof. |

### Food Store and Mess Hall (`mess_hall`)

Dry stores and a hot meal after every raid. Long, low and warm. Chimney smoke, a triangle bell, navy tin roof.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Dry store | 15 metal, 40 wood | carry 50 more of each resource; each raid held: +4 food | Raised timber store with a loading step. |
| 2. Mess hall | 35 metal, 60 wood, 2 circuitry, 2 rubber | carry 120 more of each resource; each raid held: +7 food | Long hall, brick chimney and outdoor tables. |
| 3. Supply depot | 60 metal, 90 wood, 5 circuitry, 4 rubber | carry 250 more of each resource; each raid held: +11 food | Grain silo and a cold room. |

## Eden

### Water Purifier (`water_purifier`)

Springwater know-how from the Crimson Hollow. Round forms, clear blue water, crimson vine. The one clean-looking thing in the yard.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Drip filter | 25 metal, 15 wood, 3 circuitry, 3 rubber | each raid held: +5 water | Clay filter drum and a hand pump. |
| 2. Settling tanks | 45 metal, 20 wood, 7 circuitry, 6 rubber | each raid held: +9 water | Two open tanks with reed beds. |
| 3. Purifier house | 75 metal, 25 wood, 14 circuitry, 10 rubber | food heals +3; each raid held: +15 water | Glazed tank tower with red vine up one side. |

### Hydroponics House (`hydroponics`)

Red-leaf crops under glass, whatever the dust does. Glass, white timber and red leaves. Lit from inside at night.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Cold frame | 20 metal, 25 wood, 2 circuitry, 3 rubber | each raid held: +4 food | Low glass frames and seed trays. |
| 2. Glasshouse | 40 metal, 40 wood, 6 circuitry, 6 rubber | food heals +4; each raid held: +8 food | Arched glasshouse with growing racks. |
| 3. Garden dome | 70 metal, 55 wood, 12 circuitry, 10 rubber | food heals +8; each raid held: +13 food | Glass dome around one crimson tree. |

## Order of the Ashen Rose

### Field Hospital (`field_hospital`)

The Sisters patch you up after every raid. Mission limestone and clean canvas. Red rose painted large on the roof.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Aid tent | 15 metal, 25 wood, 2 circuitry, 2 rubber | food heals +3; restores 25 HP after a raid | White ridge tent with a red rose on the side. |
| 2. Infirmary | 35 metal, 40 wood, 6 circuitry, 4 rubber | food heals +6; restores 50 HP after a raid | Limestone ward joined to the tent. |
| 3. Surgery | 60 metal, 55 wood, 12 circuitry, 6 rubber | food heals +10; max HP +10; restores 100 HP after a raid | Arcaded front, lamp-lit theatre and a water tank. |

### Chapel of the Ashen Rose (`chapel`)

Stand a little longer than you should. Spanish colonial mission in miniature. Candle-warm, smoke-stained, roses in the ironwork.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Shrine | 15 metal, 25 wood | max HP +10 | Limestone niche with candles. |
| 2. Chapel | 40 metal, 45 wood, 3 circuitry, 2 rubber | max HP +20; 1 less damage per hit | Plain mission chapel with a round window. |
| 3. Bell mission | 75 metal, 65 wood, 8 circuitry, 4 rubber | max HP +35; 1 less damage per hit; food heals +4 | Bell wall with three bells and a flame that never goes out. |

## Brazos Boneyard

### Salvage Yard (`salvage_yard`)

Pull usable metal and timber out of the wrecks. The yard's own work: rail timber, brown paint, amber wheel mark.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Sorting pen | 10 metal, 10 wood | each raid held: +5 metal, +5 wood | Pallet pen of sorted junk. |
| 2. Cutting shed | 25 metal, 25 wood, 1 circuitry, 1 rubber | each raid held: +9 metal, +10 wood | Saw shed and a hand crane. |
| 3. Salvage line | 50 metal, 45 wood, 4 circuitry, 3 rubber | each raid held: +14 metal, +15 wood, +1 rubber | Conveyor between two containers. |

### Locomotive Repair Shop (`repair_shop`)

The yard gang patches your walls between raids. Red brick and riveted steel, big amber gantry.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Tool shed | 20 metal, 20 wood, 1 circuitry, 1 rubber | repairs 20% of wall damage after a raid | Shed with a welding cart. |
| 2. Smithy | 45 metal, 30 wood, 4 circuitry, 3 rubber | each raid held: +1 circuitry; repairs 45% of wall damage after a raid | Forge, anvil and a chimney. |
| 3. Erecting shop | 75 metal, 45 wood, 8 circuitry, 5 rubber | each raid held: +3 circuitry; repairs 100% of wall damage after a raid | Tall bay with a gantry and half a boiler inside. |

### Settlers' Bunkhouse (`bunkhouse`)

People need roofs. People with roofs pay their way. Boxcar at street level, western hotel above.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Bunk car | 15 metal, 30 wood | max HP +5; each raid held: +8 caps | Boxcar with a porch and a stove. |
| 2. Boarding house | 30 metal, 55 wood, 2 circuitry, 1 rubber | max HP +10; each raid held: +16 caps | Two floors, outside stair and a washing line. |
| 3. Rail hotel | 55 metal, 85 wood, 6 circuitry, 3 rubber | max HP +15; each raid held: +26 caps, +2 food | Painted false front with a balcony. |

### Gun Nest (`gun_nest`)

Turrets on their own battery. Nothing to wire. Boiler plate and sandbags, amber warning stripe.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Single mount | 25 metal, 10 wood, 3 circuitry, 1 rubber | 1 turret (6 damage, 14 m) | Scrap ring with one turret. |
| 2. Twin mount | 45 metal, 20 wood, 7 circuitry, 3 rubber | 2 turrets (7 damage, 16 m) | Two turrets behind plate. |
| 3. Battery | 75 metal, 30 wood, 14 circuitry, 5 rubber | 3 turrets (9 damage, 18 m) | Three turrets and a raised rear mount. |

### Watch Post (`watch_post`)

Yard hands take turns on the line. Rail timber, tin roof, a brass bell.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Sentry box | 10 metal, 25 wood | 1 yard hand (7 damage, 22 m) | One yard hand behind planks. |
| 2. Double post | 25 metal, 45 wood, 2 circuitry, 1 rubber | 2 yard hands (8 damage, 24 m) | Second hand and a lamp. |
| 3. Watch platform | 45 metal, 75 wood, 5 circuitry, 2 rubber | 2 lookouts (14 damage, 30 m) | Raised deck under a tin roof. |

## Left open

Wattz Consumer Electronics is the only one of the seven world-bible factions without buildings here, because the request did not list any. Ordo Machina's rival rule already names it.
