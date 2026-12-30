# Building catalogue: Brazos Boneyard plots

The turntable is the plaza: four outdoor plots face it, one in each quarter, with rails and parked cars between them; the powerhouse and the water tower stand on either side of the front corridor. Two endgame slots stand in the train shed, one on each side of the engine. The perimeter is strings of abandoned cars to the south and west, loose container stacks by the east and west gates, and two buildings in the north-west corner. The main way in is the wide front corridor, facing the shed, with smaller gates east and west and a boxcar to climb through on the Dallas line; it only looks like a wall once it is upgraded. Clear one, choose what it is for, and the crew raises it. It upgrades itself after a raid when the materials are there, or at once by hand. Large buildings are one per yard. A building cannot stand while its faction's rival has one standing. Pulling a building down returns half of what went into it.

Power opens the yard. Each plot opens once the yard makes enough of it, tiers 2 and 3 of any building need 20 and 45 power, and every building draws some. When there is too little, the later plots go dark: no bonus, yield, turret or crew until it is back. The powerhouse makes most of it; up to 4 hand-built generators add what their own wires do not use. Hand-built lights, turrets and pumps still need a wire to a generator.

| Plot | Size | Opens at | Position |
|---|---|---|---|
| Plot 1, north-east | large | start | 14.86, -4.4 |
| Plot 2, south-east | large | 14 | 11.26, 10.5 |
| Plot 3, south-west | large | 34 | -5.72, 14.3 |
| Plot 4, north-west | large | 34 | -15.27, 2.01 |
| Powerhouse | power | start | -15.5, 21.6 |
| Container row, north | wall | start | 33.57, -15.13 |
| Container row, south | wall | start | 38.6, 11.4 |
| South train, east | wall | start | 20.4, 28.13 |
| South train, west | wall | start | -27.6, 24.98 |
| Siding cars, east | wall | start | 34.9, 20 |
| West train | wall | start | -48.68, 14.76 |
| Container row, west | wall | start | -38.8, -8.4 |
| Train shed, left bays | major | 50 | -7.5, -24 |
| Train shed, right bays | major | 50 | 11.63, -20.3 |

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
| Ordo Machina (`ordo`) | Wattz Consumer Electronics | Oil-dark crimson, brass valve wheel with a flame at the hub. Stencilled hymn numbers along the hoist. |
| Half-Life Syndicate (`ledger`) | Order of the Ashen Rose | Bottle green and black, a coin half eaten away, three dots for the three families. Buzzing green neon edge. |
| Texas Rangers (`rangers`) | Asphalt Comanches | Navy field, bone star inside a peso ring, one red bar at the foot. Sun-faded canvas. |
| Eden (`eden`) | none | Undyed cotton, one crimson leaf on a green stem. Hand-stitched edge. |
| Order of the Ashen Rose (`rose`) | Half-Life Syndicate | Ash-white field, charcoal cross, dark red rose at the crossing. Singed lower edge. |
| Wattz Consumer Electronics (`wattz`) | Ordo Machina | Showroom teal with a rising row of yellow signal bars over a cream shelf line. Clean pre-war retail graphics, sun-faded. |
| Brazos Boneyard (`yard`) | none | Rail brown, amber locomotive wheel on a rail. The yard's own mark, for anything no faction owns. |

## Asphalt Comanches

### War-Rig Garage (`war_rig_garage`)

Road crews strip, plate and tune your truck. Low and wide, drive-through front. Tyres, chains, orange spray paint, a bent highway sign as the shop board.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Chop shop | 130 metal, 50 wood, 12 circuitry, 24 rubber | draws 8 power; truck hull +60; truck gun damage +6 | One black container and a tyre-walled bay under a stretched tarp. |
| 2. Rig bay | 210 metal, 70 wood, 24 circuitry, 45 rubber | draws 13 power; truck hull +120; truck gun damage +14 | Second bay with a chain hoist, exhaust-pipe fence and a painted ramp. |
| 3. Thunder garage | 320 metal, 90 wood, 45 circuitry, 80 rubber | draws 19 power; truck hull +200; truck gun damage +25 | Raised cab-over office, flame stacks and a truck nose bolted over the door. |

### Steel Scrap Shelter (`scrap_shelter`)

Salvage runners drop a share of every haul here. Open-fronted, everything stacked by metal. Orange crane arm is the landmark.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Lean-to | 20 metal, 20 wood, 2 rubber | draws 2 power; each raid held: +10 metal, +2 rubber | Corrugated lean-to over a sorted scrap heap. |
| 2. Scrap hall | 45 metal, 30 wood, 2 circuitry, 4 rubber | draws 4 power; each raid held: +18 metal, +4 rubber | Closed hall, magnet crane and a weigh-in window. |
| 3. Breaker's yard | 75 metal, 40 wood, 6 circuitry, 6 rubber | draws 7 power; each raid held: +28 metal, +6 rubber, +1 circuitry | Shredder tower with a chute into stacked bales. |

### Tyre Works (`tyre_works`)

Old tyres go in the pot. New tyres come out. Do not ask what else goes in the pot. Black tin, orange stripes, boiling vats and tyres stacked like coins.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Melting pot | 25 metal, 15 wood, 1 circuitry | draws 1 power; each raid held: +5 rubber | One vat under a tin lean-to and a great many tyres. |
| 2. Mould press | 50 metal, 30 wood, 4 circuitry, 3 rubber | draws 4 power; truck hull +20; each raid held: +9 rubber | A tyre press and rollers to carry them out. |
| 3. Tread mill | 80 metal, 40 wood, 10 circuitry, 6 rubber | draws 7 power; truck hull +45; each raid held: +14 rubber, +4 metal | A second vat, a tall stack and an arch of tyres. |

## Texas Brotherhood

### Power Armour Workshop (`power_armour_works`)

Frames, seals and plate fitted to your measure. Heavy, symmetrical, bolted steel over concrete. Cold white work lights.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Fitting bay | 140 metal, 30 wood, 28 circuitry, 14 rubber | draws 9 power; 2 less damage per hit; max HP +15 | Concrete-grey bunker front with one lit armour gantry. |
| 2. Frame shop | 220 metal, 45 wood, 55 circuitry, 24 rubber | draws 14 power; 4 less damage per hit; max HP +30 | Second gantry, overhead rail and a coolant tank. |
| 3. Paladin forge | 330 metal, 60 wood, 95 circuitry, 36 rubber | draws 20 power; 6 less damage per hit; max HP +60 | Armoured blast door, roof exhaust and a star in brass. |

### Knight and Paladin Barracks (`knights_barracks`)

Knights stand your lines whenever a raid comes. Quonset roof, straight lines, everything numbered.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Bunk room | 40 metal, 25 wood, 2 circuitry, 2 rubber | draws 2 power; 1 knight (9 damage, 24 m) | Half-buried bunkhouse behind sandbags. |
| 2. Knights' barracks | 70 metal, 40 wood, 6 circuitry, 4 rubber | draws 4 power; 2 knights (11 damage, 26 m) | Second wing, weapons rack and a parade mast. |
| 3. Paladin hall | 115 metal, 55 wood, 14 circuitry, 6 rubber | draws 6 power; 3 paladins (15 damage, 28 m) | Watch room on the roof with armoured shutters. |

## Ordo Machina

### Energy Weapons Workshop (`energy_works`)

Clerics retune your guns and bless the cells. Half chapel, half switch room. Tall gable, brass and oil-dark red, blue-white coil light.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Bench shrine | 30 metal, 10 wood, 8 circuitry, 2 rubber | draws 4 power; weapon damage +2 | Red-draped bench under a brass coil. |
| 2. Coil house | 50 metal, 15 wood, 16 circuitry, 4 rubber | draws 7 power; weapon damage +4; shots cost 1 less AP | Glass-fronted coil house with a cell-charging rack. |
| 3. Lance chapel | 80 metal, 20 wood, 28 circuitry, 6 rubber | draws 11 power; weapon damage +7; shots cost 1 less AP | Twin discharge spires over a round window. |

### Turret Control Centre (`turret_control`)

A choir of relays aims every turret in the yard. Vertical and wired. The mast is the landmark; cables run down to a brass console.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Relay hut | 30 metal, 10 wood, 10 circuitry, 2 rubber | draws 3 power; turret damage +4; turret range +2 m | Hut of humming relays with one dish. |
| 2. Fire control | 50 metal, 15 wood, 20 circuitry, 4 rubber | draws 6 power; turret damage +8; turret range +4 m | Second storey, screen wall and a sweeping antenna. |
| 3. Machine choir | 85 metal, 20 wood, 34 circuitry, 6 rubber | draws 10 power; turret damage +14; turret range +7 m | Lattice mast with four dishes and a red beacon. |

### Cinder Foundry (`cinder_foundry`)

Scrap goes in a wreck and comes out a wall. The Ordo sing to the furnace. It sings back. Brick furnace, brass valves, crimson hoods and a bed of glowing moulds.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Hearth | 130 metal, 45 wood, 14 circuitry, 10 rubber | draws 8 power; each raid held: +12 metal; repairs 25% of wall damage after a raid | One brick furnace and a sand floor to pour into. |
| 2. Casting floor | 210 metal, 65 wood, 28 circuitry, 20 rubber | draws 13 power; each raid held: +22 metal; repairs 50% of wall damage after a raid | A crucible on an overhead beam and a second row of moulds. |
| 3. Furnace choir | 320 metal, 85 wood, 55 circuitry, 34 rubber | draws 19 power; truck hull +40; each raid held: +36 metal, +2 circuitry; repairs 100% of wall damage after a raid | Organ pipes for flues and a brass wheel over the fire. |

## Half-Life Syndicate

### Trading Post (`trading_post`)

The families buy, sell and skim. You get a cut. Stacked containers like the two reference pictures: outside stairs, awnings, road signs, laundry, green neon.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Stall | 20 metal, 30 wood, 1 circuitry, 1 rubber | draws 1 power; prices better by 1 caps; each raid held: +15 caps | Green awning on a cut-open container. |
| 2. Exchange | 40 metal, 45 wood, 4 circuitry, 2 rubber | draws 3 power; prices better by 2 caps; each raid held: +28 caps | Upper sales floor, stairs and a neon coin. |
| 3. Night market | 65 metal, 65 wood, 10 circuitry, 4 rubber | draws 5 power; prices better by 3 caps; each raid held: +45 caps | Third box on stilts, string lights and a cage till. |

### Mercenary Quarters (`mercenary_quarters`)

Hired guns. They turn out only if you can pay. Saloon with gun ports. Shabby, busy, green bulbs, a chalkboard of wages.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Flophouse | 25 metal, 30 wood, 1 circuitry, 1 rubber | draws 1 power; 2 hired guns (7 damage, 22 m), 10 caps a raid | Two bunks, a bar and a price list. |
| 2. Gun hall | 45 metal, 45 wood, 4 circuitry, 3 rubber | draws 3 power; 3 hired guns (9 damage, 24 m), 18 caps a raid | Balcony, ammo cage and a boxing ring. |
| 3. Company house | 75 metal, 60 wood, 9 circuitry, 5 rubber | draws 5 power; 4 contractors (12 damage, 24 m), 28 caps a raid | Rooftop bar behind steel plate. |

### Long Odds Casino (`long_odds`)

The Syndicate takes a cut of every bet. You take a cut of the Syndicate. Nobody audits. Stacked containers, green neon, card tables and one honest slot machine.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Card room | 110 metal, 60 wood, 16 circuitry, 8 rubber | draws 8 power; each raid held: +40 caps | A container bar with two card tables out front. |
| 2. Slot hall | 180 metal, 95 wood, 38 circuitry, 16 rubber | draws 13 power; each raid held: +75 caps; 1 bouncer (12 damage, 20 m) | A second container of slot machines and a caged cashier. |
| 3. The big house | 280 metal, 130 wood, 75 circuitry, 28 rubber | draws 19 power; each raid held: +120 caps; 2 bouncers (16 damage, 22 m) | High-roller box upstairs under a neon half-coin. |

## Texas Rangers

### Ranger Station (`ranger_station`)

Marksmen with long rifles watch the approaches. Frontier law office: timber, limestone, tin roof, star over the door.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Outpost | 25 metal, 40 wood, 1 circuitry, 1 rubber | draws 1 power; 1 ranger (24 damage, 38 m) | Timber hut and porch with a notice board. |
| 2. Station house | 45 metal, 65 wood, 4 circuitry, 2 rubber | draws 3 power; reload quicker (2); 1 ranger (34 damage, 42 m) | Stone foot, cells and a radio aerial. |
| 3. Company station | 75 metal, 95 wood, 9 circuitry, 4 rubber | draws 5 power; reload quicker (4); 2 rangers (38 damage, 46 m) | Timber lookout tower with a peaked roof. |

### Food Store and Mess Hall (`mess_hall`)

Dry stores and a hot meal after every raid. Long, low and warm. Chimney smoke, a triangle bell, navy tin roof.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Dry store | 15 metal, 40 wood | draws 1 power; carry 50 more of each resource; each raid held: +4 food | Raised timber store with a loading step. |
| 2. Mess hall | 35 metal, 60 wood, 2 circuitry, 2 rubber | draws 3 power; carry 120 more of each resource; each raid held: +7 food | Long hall, brick chimney and outdoor tables. |
| 3. Supply depot | 60 metal, 90 wood, 5 circuitry, 4 rubber | draws 6 power; carry 250 more of each resource; each raid held: +11 food | Grain silo and a cold room. |

### Ranger Arsenal (`ranger_arsenal`)

Every rifle cleaned, zeroed and signed for. Lose one and you explain it to the wall. Limestone strong room, timber racks, navy trim and a firing lane.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Gun room | 120 metal, 70 wood, 14 circuitry, 8 rubber | draws 8 power; weapon damage +3 | A stone strong room with a rack and a bench. |
| 2. Proving lane | 200 metal, 100 wood, 30 circuitry, 16 rubber | draws 13 power; weapon damage +5; reload quicker (2) | A firing lane with steel targets and a loading bench. |
| 3. State armoury | 300 metal, 140 wood, 60 circuitry, 28 rubber | draws 19 power; weapon damage +8; reload quicker (3); 1 ranger (40 damage, 46 m) | A vault door, a rifle loft and the star over both. |

## Eden

### Water Purifier (`water_purifier`)

Springwater know-how from the Crimson Hollow. Round forms, clear blue water, crimson vine. The one clean-looking thing in the yard.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Drip filter | 25 metal, 15 wood, 3 circuitry, 3 rubber | draws 3 power; each raid held: +5 water | Clay filter drum and a hand pump. |
| 2. Settling tanks | 45 metal, 20 wood, 7 circuitry, 6 rubber | draws 5 power; each raid held: +9 water | Two open tanks with reed beds. |
| 3. Purifier house | 75 metal, 25 wood, 14 circuitry, 10 rubber | draws 8 power; food heals +3; each raid held: +15 water | Glazed tank tower with red vine up one side. |

### Hydroponics House (`hydroponics`)

Red-leaf crops under glass, whatever the dust does. Glass, white timber and red leaves. Lit from inside at night.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Cold frame | 20 metal, 25 wood, 2 circuitry, 3 rubber | draws 3 power; each raid held: +4 food | Low glass frames and seed trays. |
| 2. Glasshouse | 40 metal, 40 wood, 6 circuitry, 6 rubber | draws 6 power; food heals +4; each raid held: +8 food | Arched glasshouse with growing racks. |
| 3. Garden dome | 70 metal, 55 wood, 12 circuitry, 10 rubber | draws 9 power; food heals +8; each raid held: +13 food | Glass dome around one crimson tree. |

### Eden Biodome (`biodome`)

A whole summer kept under glass. It is the only place in Texas that smells of rain. White ribs, clean glass, raised beds and a red-leafed tree.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Glasshouse | 100 metal, 60 wood, 18 circuitry, 20 rubber | draws 9 power; max HP +10; each raid held: +8 food, +5 water | One glass vault over four beds. |
| 2. Rain room | 170 metal, 90 wood, 40 circuitry, 36 rubber | draws 14 power; max HP +20; each raid held: +14 food, +10 water | A second vault, a rain tank and misting pipes. |
| 3. The Garden | 260 metal, 120 wood, 75 circuitry, 56 rubber | draws 20 power; max HP +35; food heals +5; each raid held: +22 food, +16 water | A raised lantern of glass with a red tree under it. |

## Order of the Ashen Rose

### Field Hospital (`field_hospital`)

The Sisters patch you up after every raid. Mission limestone and clean canvas. Red rose painted large on the roof.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Aid tent | 15 metal, 25 wood, 2 circuitry, 2 rubber | draws 2 power; food heals +3; restores 25 HP after a raid | White ridge tent with a red rose on the side. |
| 2. Infirmary | 35 metal, 40 wood, 6 circuitry, 4 rubber | draws 5 power; food heals +6; restores 50 HP after a raid | Limestone ward joined to the tent. |
| 3. Surgery | 60 metal, 55 wood, 12 circuitry, 6 rubber | draws 8 power; food heals +10; max HP +10; restores 100 HP after a raid | Arcaded front, lamp-lit theatre and a water tank. |

### Chapel of the Ashen Rose (`chapel`)

Stand a little longer than you should. Spanish colonial mission in miniature. Candle-warm, smoke-stained, roses in the ironwork.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Shrine | 15 metal, 25 wood | draws 1 power; max HP +10 | Limestone niche with candles. |
| 2. Chapel | 40 metal, 45 wood, 3 circuitry, 2 rubber | draws 2 power; max HP +20; 1 less damage per hit | Plain mission chapel with a round window. |
| 3. Bell mission | 75 metal, 65 wood, 8 circuitry, 4 rubber | draws 4 power; max HP +35; 1 less damage per hit; food heals +4 | Bell wall with three bells and a flame that never goes out. |

### Ashen Cathedral (`ashen_cathedral`)

The Sisters bury the dead and argue with the dying. They usually win the argument. Limewashed nave, clay roof, iron roses and far too many candles.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Nave | 110 metal, 70 wood, 12 circuitry, 8 rubber | draws 7 power; 1 less damage per hit; restores 40 HP after a raid | A limewashed nave with a row of pews and an altar. |
| 2. Cloister | 190 metal, 105 wood, 26 circuitry, 16 rubber | draws 12 power; 2 less damage per hit; 1 sister (14 damage, 18 m); restores 80 HP after a raid | A cloister of arches, a bell and a wall of candles. |
| 3. Cathedral | 290 metal, 150 wood, 55 circuitry, 28 rubber | draws 18 power; 4 less damage per hit; max HP +20; 2 sisters (20 damage, 20 m); restores 150 HP after a raid | Twin towers and a rose window lit from behind. |

## Wattz Consumer Electronics

### Robot Works (`robot_works`)

Wattz service machines, rebuilt to hold the wall. They need no wage and no sleep. Clean teal assembly cells behind glass, yellow gantries, robots on the line.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Repair line | 120 metal, 25 wood, 40 circuitry, 14 rubber | draws 10 power; each raid held: +2 circuitry; 2 robots (14 damage, 20 m) | One glass-fronted cell and a parts conveyor. |
| 2. Assembly line | 200 metal, 35 wood, 75 circuitry, 26 rubber | draws 15 power; each raid held: +3 circuitry; 3 robots (20 damage, 22 m) | Second cell, overhead gantry and a charging row. |
| 3. Automaton plant | 300 metal, 50 wood, 120 circuitry, 40 rubber | draws 21 power; each raid held: +4 circuitry; 4 robots (30 damage, 25 m) | Full line under a yellow crane, with a control booth. |

### Wattz Showroom (`wattz_showroom`)

Pre-war gadgets at post-war prices. The sale has been ending soon for two hundred years. Teal panels, a glass front, radios on every shelf and a dish on top.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Shop floor | 30 metal, 15 wood, 6 circuitry, 2 rubber | draws 2 power; each raid held: +3 circuitry | A glass-fronted shop with shelves of radios. |
| 2. Service counter | 55 metal, 25 wood, 14 circuitry, 4 rubber | draws 4 power; turret range +2 m; each raid held: +5 circuitry | A repair counter at the side and an aerial mast. |
| 3. Flagship store | 85 metal, 40 wood, 26 circuitry, 7 rubber | draws 7 power; turret range +4 m; each raid held: +8 circuitry, +10 caps | A lit sign over the roof and a dish that finds things. |

## Brazos Boneyard

### Salvage Yard (`salvage_yard`)

Pull usable metal and timber out of the wrecks. The yard's own work: rail timber, brown paint, amber wheel mark.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Sorting pen | 10 metal, 10 wood | each raid held: +5 metal, +5 wood | Pallet pen of sorted junk. |
| 2. Cutting shed | 25 metal, 25 wood, 1 circuitry, 1 rubber | draws 3 power; each raid held: +9 metal, +10 wood | Saw shed and a hand crane. |
| 3. Salvage line | 50 metal, 45 wood, 4 circuitry, 3 rubber | draws 6 power; each raid held: +14 metal, +15 wood, +1 rubber | Conveyor between two containers. |

### Locomotive Repair Shop (`repair_shop`)

The yard gang patches your walls between raids. Red brick and riveted steel, big amber gantry.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Tool shed | 20 metal, 20 wood, 1 circuitry, 1 rubber | draws 2 power; repairs 20% of wall damage after a raid | Shed with a welding cart. |
| 2. Smithy | 45 metal, 30 wood, 4 circuitry, 3 rubber | draws 4 power; each raid held: +1 circuitry; repairs 45% of wall damage after a raid | Forge, anvil and a chimney. |
| 3. Erecting shop | 75 metal, 45 wood, 8 circuitry, 5 rubber | draws 7 power; each raid held: +3 circuitry; repairs 100% of wall damage after a raid | Tall bay with a gantry and half a boiler inside. |

### Settlers' Bunkhouse (`bunkhouse`)

People need roofs. People with roofs pay their way. Boxcar at street level, western hotel above.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Bunk car | 15 metal, 30 wood | max HP +5; each raid held: +8 caps | Boxcar with a porch and a stove. |
| 2. Boarding house | 30 metal, 55 wood, 2 circuitry, 1 rubber | draws 2 power; max HP +10; each raid held: +16 caps | Two floors, outside stair and a washing line. |
| 3. Rail hotel | 55 metal, 85 wood, 6 circuitry, 3 rubber | draws 4 power; max HP +15; each raid held: +26 caps, +2 food | Painted false front with a balcony. |

### Dining Car Saloon (`dining_car`)

A railway dining car that stopped for lunch and never left. The coffee is older than the car. A cream and brown dining car on its own wheels, with a deck and lights.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Lunch counter | 20 metal, 35 wood | draws 1 power; shots cost 1 less AP; each raid held: +6 caps | The car, a step up and a counter inside. |
| 2. Supper deck | 40 metal, 60 wood, 3 circuitry, 2 rubber | draws 3 power; shots cost 1 less AP; food heals +3; each raid held: +14 caps | A timber deck with tables under strung bulbs. |
| 3. Rooftop bar | 65 metal, 90 wood, 8 circuitry, 4 rubber | draws 5 power; shots cost 2 less AP; food heals +6; each raid held: +24 caps, +3 food | A bar on the roof with the yard wheel lit over it. |

### Powerhouse (`powerhouse`)

Everything useful runs off this. More power opens more plots and higher tiers. Brick engine hall with tall stacks and a switchyard.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Diesel shed | 25 metal, 15 wood, 2 circuitry, 2 rubber | **makes 14 power** | Two salvaged locomotive generators under a tin roof. |
| 2. Boiler hall | 60 metal, 30 wood, 8 circuitry, 5 rubber | **makes 34 power** | Brick hall, a coal boiler and its stack. |
| 3. Turbine hall | 110 metal, 45 wood, 18 circuitry, 8 rubber | **makes 84 power** | Long turbine hall, twin stacks and a humming switchyard. |

### Yard Wall (`battlement`)

Nobody would take it for a wall yet: just freight that never left. A parked train on the west and south, loose container stacks on the east, one car missing at each entrance.

| Tier | Cost | Does | Looks like |
|---|---|---|---|
| 1. Boarded walk | 30 metal, 12 wood |  | Gaps closed, boards along the roofs and stairs up from the yard. |
| 2. Battlements | 55 metal, 20 wood, 1 circuitry, 2 rubber | draws 1 power | Scrap-iron battlements and work lamps along the walk. |
| 3. Gun wall | 90 metal, 25 wood, 8 circuitry, 4 rubber | draws 3 power; 1 turret (8 damage, 22 m) | A covered gun post beside the gate. |
