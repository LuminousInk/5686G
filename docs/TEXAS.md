# Texas corridor atlas

[Open the corridor map in PNG](texas-corridor.png) · [Open the local model guide in PNG](local-model-map.png)

The corridor map shows 21 travel sites, three roadside stops and the eight numbered views. Dallas is to the right. The compass marks geographic north. Each grid square is one game kilometre across. The lower chart shows the full range of heights at each cross section and the ground beneath the main road. The gold line follows the terrain under bridges. The map uses the shipped 8 m surface and its shaded relief.

![Texas relief, sites and elevation profile](texas-corridor.png)

Choose **World Flythrough** on the title screen to visit eight camera paths from the highway to Dallas. This loads the playable world and keeps the simulation paused. No save is required or written. Each stop loads behind a locator map. The film contains about 30 seconds of camera motion. In the game, streaming adds time between stops.

- **Space** pauses or resumes the camera. **Left** and **Right** change stops. **1–8** go directly to a stop.
- Click a segment at the bottom to jump to that point. Drag within the current segment to scrub through the view.
- Drag the landscape to look around and scroll to zoom. **R** resets the view. **H** hides or restores the controls. **Esc** returns to the title.

### Local model views

With the owner's collection loaded, choose **Local Models → Visit a location** on the title screen. The [numbered field guide](local-model-map.png) lists twelve extra close-ups. **G** and **Shift+G** step between them in either direction, skipping missing subjects. **R** reframes the current subject and **F** returns to the terrain tour. The two sets of numbers are independent. See [local downloads](../tools/models/README.md) to use the original archives.

## Faction headquarters

[Open the faction map in PNG](factions.png). Each pin uses the headquarters sector in the world bible. The distances are straight lines from the yard. The three families share the Fort Worth Stockyards. The Circuit of the Americas is the Comanches’ proving ground, while their base is at Nuk-ee’s.

In the game or the tour, press **N**, then **F** or **Show factions**. Point to a name or its marker for the region and type of power. Gold rings show travel availability. The map shows all headquarters without marking them as visited. Press **F** on the map to restore the place names. Free flight still uses **F** when the map is closed.

## Gameplay map

Press **N** on foot or in the buggy to pause and open the terrain map. Use **R** to switch between relief and geographic imagery. Scroll to zoom around the cursor, drag to pan and press **Home** to fit the corridor. Hover over the relief for elevation relative to the Brazos Boneyard. Contours close from 20 m to 10 m to 5 m as you zoom in. The scale bar uses game metres. Right-click a discovered gold ring to travel when travel is available. Press **N** or **Esc** to return. **M** opens the yard defense view.

The pale points are Census places, and teal points are selected landmarks. The railway is pink. The red marker follows the player. Location names on the geographic layer do not imply that each place contains a quest or building.

### Explore from the title screen

- Press **F** during a shot to fly freely. Use **WASD** for horizontal motion, **Q** to descend and **E** to climb. Hold **Shift** for speed. Drag to turn, scroll to change the lens and press **R** to face up the corridor.
- Press **N** during the tour to bring up the map. Gold rings show all 21 sites. Right-click or double-click a point to look down on it. The camera follows the actual streamed terrain and stays above the ground. It can pass through structures and trees.
- **F** returns to the original camera path at the point you left it. **1–8** jump to other shots. Leaving the tour unloads the scene. No fast-travel sites, quests or items are awarded.

## Coordinates

The Brazos Boneyard in Temple (31.089641, −97.349935) is the simulation origin. Downtown San Antonio (29.4241, −98.4936) is at (−960, +7360) and downtown Dallas (32.7767, −96.7970) at (−960, −6640) in game X/Z metres. The atlas and corridor JSON retain the San Antonio reference. Subtract yard_origin from atlas X/Z to get simulation X/Z. The UTM 14N vector between the two cities defines the corridor axis, roughly 23° east of grid north. The fitted landscape map turns this axis towards the right and draws a north arrow. One game metre represents 28.95216 real metres horizontally. The main corridor is 5 × 14 km with a 399 m southern apron and 190 m Dallas extension.

The 449 × 705 terrain grid stores little-endian 16-bit metre samples every 32 game metres, starting at atlas (−7168, −18432). The atlas exports its original 159 × 458 window from row 132, column 145. Negative offshore samples are clamped to sea level. The source resolution is 30 arcseconds, roughly 0.8–0.93 km on the ground. The geographic atlas reports source elevations. The in-game relief and cursor use game heights. For the landscape, subtract the 220 m reference elevation from the source height, divide by 28.95216 and multiply by 9. The terrain pass adds deterministic folds, fault scarps, terraces, washes and blast craters.

Terrain3D, Jolt and the route system share `src/world/beds.bin`, a 1024 × 2048 lattice of little-endian floats at 8 m intervals. The first sample is at (−4800, −7680) in simulation X/Z. X varies fastest. The surface tapers to the wider elevation source at the edge. Roads and tracks sample this surface along both edges. The landform pass keeps new ridges at least 25 m from road and rail samples and eases them in through 91 m. It also protects the yard, occupied sites, city grids and crossing approaches. The grading pass then smooths longitudinal profiles, blends intersecting beds and tapers cuts and fills back into the hills between 15 and 60 m from the alignment. Only the bridge decks span the river cuts. The southern rail span stays west of the San Marcos highway truss. Track grades are stylized for the compressed world.

## Landscape treatment

The offline bake uses `landforms.py` for the geology and `grade.py` for road and rail profiles. After grading, `weathering.py` routes runoff to the steepest of eight downhill neighbours at each cell. It packs nearby horizon obstruction, drainage area and convexity into the RGB channels of `catchment.png`. The ground shader uses these values to place dark sediment at the bottom of washes and brighten exposed ridges.

The I-35 corridor combines pale limestone, red clay, fractured sandstone and petroleum stains. The Chalk Basin has the highest scarps. Shadowed shale seams, scree, gullies and dry stream branches break up longer slopes. The outer clipmap continues beyond the streamed game area. Road, collision and encounter coverage end at the corridor bounds.

Three channels cross I-35. The Guadalupe and San Marcos each retain two pools. The Brazos retains three. Low reeds follow their banks. Each crossing has a truss, deck, piers and approaches. The Guadalupe landing has a salvage hoist and jetty. At Canyon Dam the reservoir meets the spillway between two rock abutments. The valve tower sits off the service jetty. A concrete cap and return walls keep the seed bank below dry. The geographic map keeps the original rivers for orientation.

The Brazos Boneyard keeps its baked yard mesh. The added rock shelves follow the original summits. Both sides of the boundary use the same sediment colour blend. In New Austin a line of guard towers and patched roofs follows the ridge above the Capitol. The Dallas approach passes a broken steelworks. At Poseidon the transfer rack connects the tank yard to the distillation columns.

Roadside vegetation, ruined sedans and power lines belong to the road chunks. The shoulders use 100 m sections within each chunk. Asphalt wear follows the distance from the centreline through bends. The northbound approach to Sunset Service passes the wrecked cab. The pumps, garage, broken sunburst sign and water tower occupy a saddle east of the lanes. A separate 192 m grid streams rock shelves, talus, yuccas, dry grass and scrub away from the highway. Each patch has its own deterministic seed. Larger rock formations use colliders built from their visible surfaces. Small stones and plants are decorative. [Ground and cliff material credits](../src/world/materials/README.md) cover the imported assets.

Photographs used only as visual references include [McKinney Falls](https://github.com/ReubenStefoni/Texas-Hill-Country-Landmarks-iOS-App/blob/f824efc5e86640f17bb5c37f80ec809d12f75e71/Landmarks/Landmarks/Resources/mckinneyfalls.jpeg), [the 360 Bridge](https://github.com/ReubenStefoni/Texas-Hill-Country-Landmarks-iOS-App/blob/f824efc5e86640f17bb5c37f80ec809d12f75e71/Landmarks/Landmarks/Resources/360bridge.jpeg) and [County Road 174 near Cedar Park](https://github.com/deblaschke/flower-slideshow/blob/41c78dfb7dd4c0eb20a8f228f7bc2d877f2a84a8/20190322T112036-County_Road_174_west_of_Cedar_Park.jpg).

## Transport and markers

The west yard lead feeds a single southern line through Austin and San Marcos to San Antonio. The east pair feeds the northern line via McGregor, Cleburne and Fort Worth to Dallas. These follow simplified FRA passenger track geometry, with a short gap joined near New Braunfels, custom yard approaches and terminal adjustments. Track counts are gameplay choices. No train simulation is included. The I-35 and I-35E centerlines are simplified and smoothed with custom Temple access and straight bridge spans. SH-130 is an approximate playable bypass.

Places are 2020 Census polygon centroids inside the bounds, including towns, villages and census-designated places. Boundaries, rivers and highways are generalized. The depot is fictional. Energy and aviation markers show approximate locations, including former military fields now in civil use.

## Save compatibility

New saves use relief.v1.json with San Antonio X/Z and height above the local terrain. If absent, the game checks temple.v1.json then roundhouse.v1.json. Legacy yard occupants stay at the depot, while distant player and vehicle poses retain their geographic position with a ground height adjustment.

## Rebuild the game relief

Use Godot 4.6, Python 3, NumPy, SciPy and Pillow. Run from the repository root. The game ships with the baked height field, drainage texture and relief image. Players can run it offline without this toolchain.

```sh
godot --headless --path src --import
godot --headless --path src --script "$PWD/tools/terrain/survey.gd" -- /tmp/texas-survey
python tools/terrain/landforms.py /tmp/texas-survey
python tools/terrain/relief_map.py
godot --headless --path src --import
```

### PNG maps

Install Python Playwright and Chromium. The first command draws a labelled plan of the world. The two angled views use the same terrain and roads. The first exaggerates relief by 2.5× to show smaller features. The other uses true game height. Append `--browser /path/to/chromium` to a Python export to select an installed browser. The finished images open offline in an ordinary photo viewer.

```sh
python tools/terrain/map_png.py /tmp/texas-survey /tmp/Texas-Terrain-4K.png
python tools/terrain/faction_map.py /tmp/texas-survey /tmp
npm ci --prefix tools/terrain/atlas
python tools/terrain/atlas/print_map.py /tmp/texas-survey /tmp/Texas-Relief.png
python tools/terrain/atlas/print_map.py /tmp/texas-survey /tmp/Texas-True-Height.png --true-height
```

### Interactive map

To build a self-contained, rotatable map, install the pinned JavaScript dependencies and use the survey directory above. Its terrain samples are about 16 m apart. Switch between true in-game height and the default 2.5× vertical exaggeration. The saved HTML runs offline in a WebGL 2 browser. Use the landmark selector or choose **Fly route** to survey the terrain.

```sh
npm ci --prefix tools/terrain/atlas
python tools/terrain/atlas/package.py /tmp/texas-survey /tmp/Texas-Relief.html
```

Click or tap the ground to trace a one-kilometre cross section along the game X axis. The dot gives the height relative to the Brazos Boneyard. The range is the difference between the highest and lowest samples on the line. Neither number changes when you exaggerate the relief. The model samples the landscape beneath buildings, bridges and vegetation.

To compare against an earlier surface, append `--before /tmp/old-survey/survey.f32` when packaging the map. Use the same origin, grid dimensions and spacing for both surveys. Drag the divider to compare the two surfaces from the same camera. Both sides share the current route overlays. The dashed trace in the cross section shows the earlier heights.

## Record the terrain tour

Use a Vulkan display with Forward+ and FFmpeg with libx264 and libass. The camera loads the main scene and streams each location. It pauses simulation, hides the HUD and records at fixed time steps. Capture speed depends on the renderer. The assembler adds place labels and existing game ambience. Append `--clean` to omit labels.

```sh
godot --path src --resolution 1280x720 --audio-driver Dummy --fixed-fps 24 \
  --script "$PWD/tools/terrain/flythrough.gd" -- /tmp/texas-frames
python tools/terrain/film.py /tmp/Texas-Flythrough.mp4 /tmp/texas-frames
```

For a three-frame location check, append `scout` and one or more shot names after the capture directory. Use a separate output folder. The full pass accepts `resume` to continue an interrupted sequence. `film.py --shots` selects a subset of complete passes.

For a printable shot index, install Python Playwright and its Chromium browser. The guide draws the route network on the same relief layer and marks the midpoint of each camera movement. It takes a representative frame from each shot and displays its chapter start time. Pass `--browser /path/to/chromium` to use an existing Chromium installation.

```sh
python tools/terrain/route_card.py /tmp/texas-survey /tmp/Texas-Route.png /tmp/texas-frames
```

### Include the film in the 3D map

The optional `--movie` flag embeds a chaptered recording. The player shows the camera location and heading alongside each clip. Choose **View on map** to centre the 3D model on the subject of the current shot. Use the clean recording to keep browser controls clear of the captions.

```sh
python tools/terrain/film.py /tmp/Texas-clean.mp4 /tmp/texas-frames --clean
python tools/terrain/atlas/package.py /tmp/texas-survey /tmp/Texas-Tour.html --movie /tmp/Texas-clean.mp4
```

### Compare two builds from the same cameras

Import both Godot projects first. Generate the camera file once from the revised terrain. The earlier project uses those exact positions, viewing directions and fields of view even when the ground height changed. Use `legacy` with the pre-tour corridor at `b522c8f`. Both captures use the outdoor lighting of their respective builds.

```sh
python tools/terrain/compare.py cameras /tmp/cameras.json
godot --path /path/to/previous/src --resolution 1280x720 --audio-driver Dummy --fixed-fps 24 \
  --script "$PWD/tools/terrain/stills.gd" -- /tmp/cameras.json /tmp/old legacy
godot --path src --resolution 1280x720 --audio-driver Dummy --fixed-fps 24 \
  --script "$PWD/tools/terrain/stills.gd" -- /tmp/cameras.json /tmp/new
python tools/terrain/compare.py pack /tmp/Compare.html /tmp/cameras.json /tmp/old /tmp/new
```

For numbered PNG sheets, replace `Compare.html` with `Compare.png` and install Playwright and Chromium.

The HTML command saves a draggable offline comparison and a ZIP of the original PNGs with the camera file. To reuse the recorded tour frames, append `yard` to the new capture command and pass the tour frame directory after `/tmp/new` in the last command.

## Rebuild the source geography

Run `python tools/texas.py /path/to/cache` from the repo root with numpy, pillow, scipy, pyproj shapely 2.1 and networkx. The following public inputs are sufficient. No network is used in play.

- [SRTM30 Plus](https://topex.ucsd.edu/WWW_html/srtm30_plus.html) from [Jaanga tiles](https://github.com/jaanga/terrain-srtm30-plus-data-10degree/tree/46eaad165957807c27702b0fe3bd27fbe1a8f89a/images), n20w100.png, n30w100.png, n20w110.png and n30w110.png. Low byte red, high byte green.
- [US Census Bureau CitySDK 2020 Texas places](https://github.com/uscensusbureau/citysdk/blob/fc5d7880529fedcde181269fc5d518767221281e/v2/GeoJSON/500k/2020/48/place.json), place.json.
- [Natural Earth public domain 1:10m vectors](https://github.com/nvkelso/natural-earth-vector/tree/ca96624a56bd078437bca8184e78163e5039ad19/geojson), ne_10m_roads.geojson, ne_10m_lakes.geojson and ne_10m_rivers_lake_centerlines.geojson (save as rivers.json).
- [FRA passenger tracks via datanews](https://github.com/datanews/amtrak-geojson/tree/4fc56c838c62daf04e08b0b1246dea743ebeaeef), amtrak-track.geojson.
- Curated coordinates in tools/texas_landmarks.tsv include [OurAirports](https://github.com/davidmegginson/ourairports-data/blob/2dcbf5ce719c477e73aaa4b1c6013bbd73fa0bc4/airports.csv) and [US energy infrastructure crosswalk](https://github.com/OilpriceAPI/us-energy-infrastructure-crosswalk/blob/268acc81655f4f0f34d10021739398c1b61cf585/data/energy_assets_v1.csv) references.

## Share the overlay

After importing the project, run `python tools/atlas/export.py /path/to/output` with Godot 4.6 on PATH and the Python dependencies above. Open Texas-Atlas.html locally to search, compare routes and inspect terrain heights. The Previous layout layer uses the original ba3426f control points. The live roads follow the current Godot curves. Import Texas-Overlay.kmz in Google Earth and enable the optional relief overlay. Texas-Places.csv includes geographic coordinates, source elevation, game X/Z and studs at 0.28 m per stud.
