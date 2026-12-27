"""Rebuild from the public datasets listed in docs/TEXAS.md. Run at repo root."""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from pyproj import Transformer
from scipy.ndimage import map_coordinates
from shapely import box, get_parts, transform
from shapely.geometry import shape
from texas_rail import branches

cache = Path(sys.argv[1])
root = Path("src/world")
proj = Transformer.from_crs(4326, 32614, always_xy=True)
a = np.array(proj.transform(-98.4936, 29.4241))
b = np.array(proj.transform(-96.797, 32.7767))
axis = (b - a) / 14000
rotation = np.array([[axis[1], -axis[0]], axis])
scale = np.linalg.norm(axis)
extent = box(-2500, -399, 2500, 14190)


def xy(ll):
    return (np.array(proj.transform(*ll.T)).T - a) @ rotation.T / (axis @ axis)


def features(file):
    return json.loads((cache / file).read_text())["features"]


def tile(i, west=100):
    # Signed little-endian SRTM30 Plus metres in R/G.
    rgb = np.array(Image.open(cache / f"n{i}w{west}.png"))
    return rgb[:, :, :2].copy().view("<i2").squeeze()


def elevation(x, north):
    utm = np.stack((x, north), -1) @ rotation + a
    lon, lat = proj.transform(utm[..., 0], utm[..., 1], direction="INVERSE")
    assert lon.min() > -110 and lon.max() < -90
    return map_coordinates(
        dem, [(40 - lat) * 120 - 0.5, (lon + 110) * 120 - 0.5], order=1, output=float
    )


dem = np.block([[tile(30,110),tile(30)], [tile(20,110),tile(20)]])
grid = elevation(*np.meshgrid(np.arange(-2528, 2529, 32), np.arange(14208, -417, -32)))
assert grid.shape == (458, 159) and 0 < grid.min() < 150 and 400 < grid.max() < 850
# Include the surrounding land for the distant Terrain3D clipmap.
wide = elevation(*np.meshgrid(np.arange(-7168,7169,32), np.arange(18432,-4097,-32)))
assert wide.shape == (705,449) and np.allclose(wide[132:590,145:304],grid)
wide.clip(min=0).round().astype("<i2").tofile(root / "texas.bin")
print("Source heights", grid.min(), grid.max(), "scale", scale)

# Eight metre display samples. Hillshade is illustrative, not a change in game height.
h = elevation(*np.meshgrid(np.arange(-2500, 2500, 8), np.arange(14186, -400, -8)))
dy, dx = np.gradient(h)
colors = np.array(
    [
        [45, 88, 88],
        [87, 130, 103],
        [172, 168, 106],
        [212, 167, 98],
        [175, 100, 62],
        [221, 177, 134],
        [255, 239, 196],
    ]
)
tint = np.stack(
    [np.interp(h, [35, 110, 180, 235, 330, 460, 650], c) for c in colors.T], -1
)
shade = np.clip(1 + 0.034 * (dx + dy), 0.55, 1.37)
image = Image.fromarray((tint * shade[..., None]).clip(0, 255).astype("uint8"))
draw = ImageDraw.Draw(image, "RGBA")
places = []
highway = set()
for file, kind in [
    ("place.json", "place"),
    ("ne_10m_lakes.geojson", "lake"),
    ("rivers.json", "river"),
    ("ne_10m_roads.geojson", "road"),
]:
    for f in features(file):
        geom = f["geometry"]
        if not geom:
            continue
        geo = shape(geom)
        if geo.is_empty or not geo.intersects(box(-100, 28, -95, 34)):
            continue
        prop = f["properties"]
        projected = transform(geo, xy)
        if kind == "place":
            center = projected.centroid
            if extent.covers(center):
                lon, lat = geo.centroid.coords[0]
                places.append(
                    [
                        prop["NAME"],
                        prop["NAMELSAD"].split()[-1],
                        round(center.x),
                        round(center.y),
                        round(lon, 5),
                        round(lat, 5),
                    ]
                )
        elif (
            kind == "road"
            and prop["name"] in ("35", "35E")
            and prop["level"] == "Interstate"
        ):
            for line in get_parts(projected):
                for x, y in line.coords:
                    if 480 < y < 13900:
                        highway.add((round(x), round(y)))
        for part in get_parts(projected.intersection(extent)):
            if part.is_empty:
                continue
            coords = (
                part.exterior.coords if part.geom_type == "Polygon" else part.coords
            )
            pts = [((x + 2500) / 8, (14190 - y) / 8) for x, y in coords]
            if len(pts) < 2:
                continue
            if kind == "place":
                draw.polygon(pts, fill=(41, 35, 22, 48), outline=(78, 50, 25, 80))
            elif kind == "lake":
                draw.polygon(pts, fill="#407784")
            elif kind == "river":
                draw.line(pts, fill="#427b88", width=2)
            else:
                draw.line(
                    pts, fill=(245, 237, 196, 172), width=2 if prop["expressway"] else 1
                )

image.save(root / "texas.png")
pois = []
for row in Path("tools/texas_landmarks.tsv").read_text().splitlines():
    name, category, lat, lon = row.split("|")
    x, y = xy(np.array([float(lon), float(lat)]))
    if abs(x) <= 2500 and -399 <= y <= 14190:
        pois.append([name, category, round(x), round(y), float(lon), float(lat)])
    else:
        print("Outside", name)
print(len(places), len(pois))
(root / "texas.json").write_text(
    json.dumps({"places": sorted(places), "poi": pois}, ensure_ascii=False)
)
# Preserve straight bridge decks and swing the freeway around the Temple sandbox.
road = [[-150, -340], [-80, -120], [0, 0], [110, 245]]
for x, y in sorted(highway, key=lambda p: p[1]):
    if 2100 < y < 2580 or 9010 < y < 9550 or 6800 < y < 8000 or 13600 < y:
        continue
    if y - road[-1][1] > 125:
        road.append([x, y])
road.extend([[1050, y] for y in (2190, 2370, 2550)])
road.extend([[932, y] for y in (9110, 9300, 9490)])
road.extend([[0, 13840], [0, 14000], [0, 14180]])
road.extend(
    [[904, 6890], [1130, 7100], [1184, 7270], [1184, 7460], [1110, 7700], [950, 7950]]
)
road.sort(key=lambda p: p[1])
route = Path("content/zones/i35_corridor.json")
plan = json.loads(route.read_text())
plan["scale"] = round(scale)
plan["stations"] = [
    {"id": i, "name": name, "north": km, "type": t}
    for i, name, km, t in [
        ("san_antonio", "San Antonio   /   Southern terminus", 0, "terminus"),
        ("san_marcos", "San Marcos   /   River crossing", 2370, "bridge"),
        ("austin", "Austin   /   SH-130 bypass", 3950, "ruins"),
        ("temple", "Temple   /   Roundhouse", 7360, "depot"),
        ("waco", "Waco   /   Brazos River", 9300, "scrapyard"),
        ("dallas", "Dallas   /   Skyline", 14000, "skyline"),
    ]
]
plan["yard_origin"] = [960, -7360]
plan["access"] = [[1023, -7325], [1085, -7325], [1184, -7325]]
yard = json.loads((route.parent / "roundhouse_greybox.json").read_text())["yard"][
    "routes"
]
plan["rail_south"], plan["rail_north"] = branches(
    cache / "amtrak-track.geojson", xy, yard, plan["yard_origin"]
)
plan["i35"] = [[x, -y] for x, y in road]
# SH-130 is a playable approximation with connectors to I-35.
bypass = xy(
    np.array(
        [
            [-97.83, 29.88],
            [-97.67, 30.05],
            [-97.62, 30.22],
            [-97.60, 30.34],
            [-97.60, 30.47],
            [-97.63, 30.56],
        ]
    )
)
points = [
    next(p for p in road if p[1] == 2190),
    *bypass.round().astype(int).tolist(),
    next(p for p in road if p[1] == 5602),
]
plan["sh130"] = [[x, -y] for x, y in points]
print(road, points)
route.write_text(json.dumps(plan, indent=2) + "\n")
