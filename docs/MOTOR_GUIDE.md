# Lone Star motor guide

Press **N** in the game to follow the route. Press **P** to compare the print with shaded relief. The standalone HTML edition also supports offline search, filters and coordinates for 21 landmarks and 39 roadside sites. The printed guide uses original landmark drawings. The four district sheets plot the actual city layout. See [projection and data sources](CITY_SURVEY.md).

## Service stops

Nine Red Rockets, fourteen billboards, eight trading posts and eight picnic shelters share the road survey. Sites face the carriageway. The survey checks nearby routes, water, slopes, sectors and other sites. The surface sampler grades the lot before terrain generation. The streamer checks every 32 metres, adds stops within 425 metres and retires them beyond 510 metres. Replacement meshes use the archive slots in `roadside_kit.gd`. Pumps, counters and shelters are physical set dressing. They have no trade or fuel service.

## Reproduce the atlas

Use Godot 4.6, Python with Pillow and NumPy, URW Base 35 OpenType fonts and Poppler. Run from the repository root. Only repeat the survey when intentionally revising the locations. Review changes to `src/world/waystops.json` before publishing.

```sh
godot --headless --path src -s "$PWD/tools/survey_stops.gd"
```

Generate the illustrated texture, print and interactive editions, then export the parcel sheets.

```sh
mkdir -p ../guide
python tools/roadbook.py ../guide
godot --headless --path src --import
godot --headless --path src -s "$PWD/tools/print_districts.gd" -- "$PWD/../guide/parcels.json"
python tools/district_plates.py ../guide
(cd ../guide && pdfunite Lone-Star-Guide.pdf Districts.pdf Lone-Star-Atlas.pdf)
```

Only the compressed in-game plate and its import settings belong in the repository. Keep the print files, HTML and raw parcel export outside it.
