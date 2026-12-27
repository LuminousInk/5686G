# Texas corridor atlas

**N** pauses play and opens the [illustrated motor guide](MOTOR_GUIDE.md) on foot or in the buggy. **P** swaps between the guide and shaded relief. Scroll over a place to zoom, drag to pan, hover for a name, press Home to fit and N or Escape to resume. Right-click an unlocked beacon to travel. **M** still opens the yard defense view. Cream dots mark Census places, teal points mark selected landmarks and pink tracks show railways. The red player marker follows your position. Red squares mark Red Rockets. Other roadside squares appear at 3× zoom. A map marker alone does not imply a quest or functioning shop.

## Coordinates

The Temple Roundhouse (31.089641, −97.349935) is the simulation origin. Downtown San Antonio (29.4241, −98.4936) is at (−960, +7360) and downtown Dallas (32.7767, −96.7970) at (−960, −6640) in game X/Z metres. The atlas and corridor JSON retain the San Antonio reference. Subtract yard_origin from atlas X/Z to get simulation X/Z. The UTM 14N vector between the two cities defines map up, roughly 23° east of grid north. One game metre represents 28.95216 real metres horizontally. The main corridor is 5 × 14 km with a 399 m southern apron and 190 m Dallas extension.

The 449 × 705 terrain grid stores little-endian 16-bit metre samples every 32 game metres, starting at atlas (−7168, −18432). The atlas exports its original 159 × 458 window from row 132, column 145. Negative offshore samples are clamped to sea level. The source resolution is 30 arcseconds, roughly 0.8–0.93 km on the ground. The atlas reports actual source elevations. Terrain3D samples at 8 m intervals, exaggerating the 220 m depot-relative relief by 9× and adding deterministic hills and ridges to suggest smaller landforms. The Temple yard pad stays level. Two meandering river channels cut across the landscape.

Terrain generation has no route inputs. Roads and tracks read the finished lattice across their full width. Their surfaces sit on a raised base that tapers into the yard. Only the bridge decks and their approaches span the channels. The southern rail span stays west of the San Marcos highway truss. Track grades are stylized for the compressed world.

## Landscape treatment

The world combines the I-35 alignment with an intentionally drier West Texas look. Local slopes support pale limestone shelves and small rocks. Scrub and sparse oak stands thin out toward the prairie north of Temple. Gravel bars and mineral deposits mark the former channels. The San Marcos wash retains one pool and the Brazos wash retains two. These pockets sit in local depressions. Most reeds are dry and the denser patches follow the remaining water. The atlas shows geographic rivers for orientation. The outer Terrain3D clipmap rings sample the wider elevation grid directly, using a linear two-channel lookup in world space. The surface continues past streamed collision tiles. Only the playable corridor has road, encounter and collision coverage. There are no camera-relative scenery rings or artificial edge cliffs. The ninefold relief exaggeration, small ridges and dry river cuts are artistic choices.

Loose scree and grass use chunk-local MultiMesh batches. Larger rocks retain their own collision mesh. Tree trunks have collision while foliage and reeds are decorative. Placement skips route envelopes and the depot. [Ground and cliff material credits](../src/world/materials/README.md) cover the imported assets.

Photographs used only as visual references include [McKinney Falls](https://github.com/ReubenStefoni/Texas-Hill-Country-Landmarks-iOS-App/blob/f824efc5e86640f17bb5c37f80ec809d12f75e71/Landmarks/Landmarks/Resources/mckinneyfalls.jpeg), [the 360 Bridge](https://github.com/ReubenStefoni/Texas-Hill-Country-Landmarks-iOS-App/blob/f824efc5e86640f17bb5c37f80ec809d12f75e71/Landmarks/Landmarks/Resources/360bridge.jpeg) and [County Road 174 near Cedar Park](https://github.com/deblaschke/flower-slideshow/blob/41c78dfb7dd4c0eb20a8f228f7bc2d877f2a84a8/20190322T112036-County_Road_174_west_of_Cedar_Park.jpg).

## Save compatibility The elevation grid resolves regional hills and valleys. It cannot resolve individual cuts or embankments.

## Transport and markers

The west yard lead feeds a single southern line through Austin and San Marcos to San Antonio. The east pair feeds the northern line via McGregor, Cleburne and Fort Worth to Dallas. These follow simplified FRA passenger track geometry, with a short gap joined near New Braunfels, custom yard approaches and terminal adjustments. Track counts are gameplay choices. No train simulation is included. The I-35 and I-35E centerlines are simplified and smoothed with custom Temple access and straight bridge spans. SH-130 is an approximate playable bypass.

Places are 2020 Census polygon centroids inside the bounds, including towns, villages and census-designated places. Boundaries, rivers and highways are generalized. The depot is fictional. Energy and aviation markers show approximate locations, including former military fields now in civil use.

New saves use relief.v1.json with San Antonio X/Z and height above the local terrain. If absent, the game checks temple.v1.json then roundhouse.v1.json. Legacy yard occupants stay at the depot, while distant player and vehicle poses retain their geographic position with a ground height adjustment.

## Offline rebuild

Run `python tools/texas.py /path/to/cache` from the repo root with numpy, pillow, scipy, pyproj shapely 2.1 and networkx. The following public inputs are sufficient. No network is used in play.

- [SRTM30 Plus](https://topex.ucsd.edu/WWW_html/srtm30_plus.html) from [Jaanga tiles](https://github.com/jaanga/terrain-srtm30-plus-data-10degree/tree/46eaad165957807c27702b0fe3bd27fbe1a8f89a/images), n20w100.png, n30w100.png, n20w110.png and n30w110.png. Low byte red, high byte green.
- [US Census Bureau CitySDK 2020 Texas places](https://github.com/uscensusbureau/citysdk/blob/fc5d7880529fedcde181269fc5d518767221281e/v2/GeoJSON/500k/2020/48/place.json), place.json.
- [Natural Earth public domain 1:10m vectors](https://github.com/nvkelso/natural-earth-vector/tree/ca96624a56bd078437bca8184e78163e5039ad19/geojson), ne_10m_roads.geojson, ne_10m_lakes.geojson and ne_10m_rivers_lake_centerlines.geojson (save as rivers.json).
- [FRA passenger tracks via datanews](https://github.com/datanews/amtrak-geojson/tree/4fc56c838c62daf04e08b0b1246dea743ebeaeef), amtrak-track.geojson.
- Curated coordinates in tools/texas_landmarks.tsv include [OurAirports](https://github.com/davidmegginson/ourairports-data/blob/2dcbf5ce719c477e73aaa4b1c6013bbd73fa0bc4/airports.csv) and [US energy infrastructure crosswalk](https://github.com/OilpriceAPI/us-energy-infrastructure-crosswalk/blob/268acc81655f4f0f34d10021739398c1b61cf585/data/energy_assets_v1.csv) references.

## Share the overlay

After importing the project, run `python tools/atlas/export.py /path/to/output` with Godot 4.6 on PATH and the Python dependencies above. Open Texas-Atlas.html locally to search, compare routes and inspect terrain heights. The Previous layout layer uses the original ba3426f control points. The live roads follow the current Godot curves. Import Texas-Overlay.kmz in Google Earth and enable the optional relief overlay. Texas-Places.csv includes geographic coordinates, source elevation, game X/Z and studs at 0.28 m per stud.
