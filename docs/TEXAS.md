# Texas corridor atlas

**N** pauses play and opens the regional map on foot or in the buggy. Scroll over a place to zoom, drag to move, hover for a name, press Home to fit and N or Escape to resume. **M** still opens the yard defense view. Cream dots mark Census places. Teal points locate selected real landmarks and the fictional depot. A red marker follows the player. Markers describe geography and do not promise a modeled building or a quest.

## Coordinates

The San Antonio central reference (29.4241, −98.4936) maps to the depot origin. Downtown Dallas (32.7767, −96.7970) is at (0, −14000) in game X/Z. The UTM 14N vector between them defines map up, roughly 23° east of grid north. Rotate the orthogonal axis clockwise for positive X. One game metre represents 28.95216 real metres. The main corridor is 5 × 14 km. The atlas includes the 399 m southern apron and 190 m Dallas extension.

The height grid contains 159 × 458 signed little-endian metre samples, starting at (−2528, −14208), spaced 32 game metres. The source resolution is 30 arcseconds, roughly 0.8–0.93 km on the ground. Terrain3D interpolates these at 8 m spacing relative to 199 m at the depot. The highway shoulders blend into level pavement. The depot pad and two local bridge cuts are engineering adjustments. Shaded relief shows the source terrain before grading. Cities are 2020 place polygon centroids inside the bounds, including towns, villages and census-designated places. Boundaries, rivers and highways are generalized for this scale. The I-35 and I-35E centerlines are simplified and smoothed with custom depot access and straight bridge spans. SH-130 is an approximate playable bypass with custom connectors.

## Offline rebuild

Run `python tools/texas.py /path/to/cache` from the repo root with numpy, pillow, scipy, pyproj and shapely 2.1. The following public inputs are sufficient. No network is used in play.

- [SRTM30 Plus](https://topex.ucsd.edu/WWW_html/srtm30_plus.html) from [Jaanga tiles](https://github.com/jaanga/terrain-srtm30-plus-data-10degree/tree/46eaad165957807c27702b0fe3bd27fbe1a8f89a/images), n20w100.png and n30w100.png. Low byte red, high byte green.
- [US Census Bureau CitySDK 2020 Texas places](https://github.com/uscensusbureau/citysdk/blob/fc5d7880529fedcde181269fc5d518767221281e/v2/GeoJSON/500k/2020/48/place.json), place.json.
- [Natural Earth public domain 1:10m vectors](https://github.com/nvkelso/natural-earth-vector/tree/ca96624a56bd078437bca8184e78163e5039ad19/geojson), ne_10m_roads.geojson, ne_10m_lakes.geojson and ne_10m_rivers_lake_centerlines.geojson (save as rivers.json).
- Curated approximate landmark coordinates in tools/texas_landmarks.tsv. The Roundhouse uses the game origin.

## Share the overlay

After importing the project, run `python tools/atlas/export.py /path/to/output` with Godot 4.6 on PATH and the Python dependencies above. Open Texas-Atlas.html locally to search, compare routes and inspect terrain heights. The Previous layout layer uses the original ba3426f control points. The live roads follow the current Godot curves. Import Texas-Overlay.kmz in Google Earth and enable the optional relief overlay. Texas-Places.csv includes geographic coordinates, source elevation, game X/Z and studs at 0.28 m per stud.
