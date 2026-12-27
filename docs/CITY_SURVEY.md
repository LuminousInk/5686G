# Urban districts

The world uses three public-domain US Census layers. The tool pins and verifies the exact source files in GitHub mirrors. Source geometries and zips stay outside the repository.

- [2025 Texas TIGER/Line primary and secondary roads](https://github.com/Gabe-Z/WRFViewerApp/tree/865c1264c732b7461fce1217f3392759859411fc/Shapefile/TX) give major street paths.
- [2018 Texas cartographic block groups, 1:500,000](https://github.com/JustinGOSSES/houston_health_insurance_viz/tree/85b03cc04d55ed399995b6188ecf251cde6af84f/data/cb_2018_48_bg_500k) guide local frontages. A statistical boundary can follow a creek, railway or property line. Fine markings are inferred edges.
- [2010 Census urbanized areas from TIGER 2014](https://github.com/boundaryissues/TIGER2014/tree/e6325ba3074e1668c6c4fe4c0d4e65c940e87d16/uac) constrain development, including gaps within the urban fabric.

## Projection and interpretation

Coordinates are projected to UTM 14N, rotated and tied to the existing travel markers. Central scales vary from 1:12 to 1:29.3. The outer suburbs are compressed further to keep the highway endpoints and original gameplay boundaries fixed. This is an adaptation. Individual parcels, building heights, fallout and bomb sites are fictional. The estimated extents below are streaming envelopes in game metres. No physical distance equivalence to another game's city is implied.

| District | Envelope | Building sites | Ruined | Impact bowls |
| --- | ---: | ---: | ---: | ---: |
| Dallas–Fort Worth | 3900 × 2130 | 2780 | 1946 | 7 |
| New Austin | 2160 × 1920 | 1400 | 980 | 4 |
| Waco | 1800 × 1560 | 700 | 490 | 3 |
| San Antone | 2160 × 1800 | 1380 | 966 | 4 |

Each site's position and bearing come from a frontage candidate. The runtime excludes the nine existing rail and road alignments, water crossings, crater interiors and authored POIs before allocating 70% of the remaining sites to broken shells. The same percentage of DFW sites nearest blast rims receives emission. The green ground and storm are continuous shading effects, so the count does not refer to green pixels. Ruins and fallout overlap. Neither percentage includes the existing named landmarks.

Street masks follow the terrain. The existing I-35, SH-130 and spur splines remain the drivable backbone. Local pavement is terrain dressing with terrain collision. The blockout does not simulate intersections or traffic. Intact shells have solid collision. Open ruins use two walls, a low debris proxy and decorative remnants. Craters change the shared height function and Jolt terrain.

## Streaming and replacements

Workers calculate lot positions, elevation, destruction and the nearest-first tile queue from immutable input. A main-thread job builds the next tagged batch in small steps. Slots use the resolver's archive lookup. Unit-sized replacement models with a bottom-centred origin belong under res://archive/landmark/city_shell.glb and res://archive/landmark/city_ruin.glb. Local +Y is up. Size is set per site. Pending art shares MultiMeshes by tile and condition with stable parcel addresses on each batch. The two urban slots are separate from unique POIs and settlements.

Publication timing covers the city job separately from POI streaming, road construction, terrain generation, rendering and deferred node destruction. Survey capture pumps jobs offline before rendering. Use the normal headless tour for timing, never the capture loop.

## Reproduction

The city compiler requires Python with NumPy, SciPy, Shapely 2, pyproj and pyshp. One checked-in JSON file contains the clipped network, candidate sites and authored impact coordinates. Runtime needs no network.

```sh
python tools/atlas/urban.py ../urban-cache
godot --headless --path src --import
godot --headless --path src -s "$PWD/tools/atlas/city_export.gd" -- "$PWD/../Texas-Cities.html"
mkdir -p ../survey ../shots
CITY_DIR="$PWD/../survey" xvfb-run -a godot --path src --resolution 1536x1024 --audio-driver Dummy --rendering-method forward_plus --rendering-driver vulkan -s "$PWD/tools/city_views.gd"
TRAILER_DIR="$PWD/../shots" bash tools/render_qa.sh
bash tools/verify.sh
```

The four survey cameras suppress atmosphere, extend shadow distance and retain landmarks at map scale. Normal gameplay cameras keep weather and distance culling. The optional trailer directory adds moving frames after the fixed reference views. The downloadable HTML uses the same Godot planner and embeds its data for offline viewing.

## Street-level pass

The Capitol portico and towers, mission portal and campanile, River Walk terraces, livestock exchange and Dealey skyline are replaceable runtime assemblies. Their appearance is original. The following photographs guided proportions and materials. No reference photographs ship with the game.

- [Capitol](https://github.com/DiscoverAustin/discover-austin/blob/master/dist/img/StateCapitol.jpg) and [UT tower](https://github.com/utexas-public-history/tower/blob/master/images/posts/lisle/present-day-tower.jpg)
- [San José archival photographs](https://github.com/GITenberg/San-Antonio-City-of-Missions_52516/tree/master/52516-h/images) and [River Walk](https://github.com/garrettkilpatrick/san-antonio-tourism-ad/blob/083e0e61e1e099876fffc88cee2eefc87bdbd9ac/images/riverwalk3.jpg)
- [Stockyards](https://github.com/fabianarosant/roteiros/blob/5ac4cc5b1ec12f23fcf88e30615c3010c773e2d7/estados-unidos/maressa-guilherme/assets/atracoes/dia-04/fort-worth-stockyards.webp) and [Dallas skyline](https://github.com/farberinc-cloud/farberinc-website/blob/299660de7f2b99fb879c846e06847acdf4355776/images/geo/dallas-tx.jpg)

Four graded courtyards blend out over 36 m. Elevation, road construction and Jolt all read the same local grade. At Fort Worth the exchange frontage sits along both sides of the approach. Flood gates contain the shallow canal. The clinic, shop displays and other small fixtures are visual dressing. Most doors, windows and shells are exterior scenery. The residents use static fallback costumes and silhouettes.

When a zone is read, the worker prepares transforms, tints, label data and collision specifications for missing civic slots. Only the main thread creates GPU resources and attaches nodes. Installing a replacement asset bypasses this dressing. City street paving remains part of the terrain material. The downtown accents in `plan.gd` refer to four surviving frontage coordinates. Review these when changing the atlas.

For a native TAA print run in a Vulkan-capable environment, after the import step, use the following command. This separate pass does not replace the gameplay FSR2 checks.

```sh
mkdir -p ../prints
CITY_PRINT=1 QA_DIR="$PWD/../prints" WORLD_VIEW=capitol,mission,stockyards,dealey,entry,chapel,walk \
  xvfb-run -a godot --fixed-fps 30 --path src --resolution 1920x1080 --audio-driver Dummy \
  --rendering-method forward_plus --rendering-driver vulkan -s "$PWD/tools/capture_bookmarks.gd" -- world
```

## Precincts and highway frontages

Thirteen fictional land-use zones follow the local street bearings. The Stockyards exchange and freight yards anchor the western approach to Dallas. New Austin has a banking core, market arcades and an eastern freight district. Waco pairs an exchange with a shipping district. San Antone separates its market, freight and exchange areas. The zone envelopes guide building choices within the existing street plan. They do not dictate a rectangular city boundary.

The district plates in the [motor guide](MOTOR_GUIDE.md) use the same placement code as the game, including relocations around roadside sites. Their red marks denote ruins, independent of radioactive staining in the Metroplex. Regenerate them after changing the road survey, impact radii or parcel rules.
