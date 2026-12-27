"""Export the offline HTML map, a Google Earth overlay and the place index."""

import base64
import csv
import io
import json
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

import numpy as np
from PIL import Image, ImageDraw
from pyproj import Transformer

folder = Path(__file__).resolve().parent
repo = folder.parents[1]
source = repo / "src/world"
output = Path(sys.argv[1]).resolve()
output.mkdir(exist_ok=True, parents=True)
with tempfile.TemporaryDirectory() as tmp:
    curves = Path(tmp) / "curves.json"
    subprocess.run(
        [
            "godot",
            "--headless",
            "--path",
            str(repo / "src"),
            "-s",
            str(folder / "curves.gd"),
            "--",
            str(curves),
        ],
        check=True,
    )
    routes = json.loads(curves.read_text())
# Complete the line through the yard using the actual cubic main and passing track.
plan = json.loads((repo / "content/zones/i35_corridor.json").read_text())
yard = json.loads((repo / "content/zones/roundhouse_greybox.json").read_text())["yard"]
ox, oz = plan["yard_origin"]
for key in ["main", "passing"]:
    pts = np.array(yard["routes"][key], dtype=float)
    path = []
    for i in range(0, len(pts) - 1, 3):
        p, q, r, s = pts[i : i + 4]
        for t in np.linspace(0, 1, 33):
            u = 1 - t
            x, z = u**3 * p + 3 * u * u * t * q + 3 * u * t * t * r + t**3 * s
            path.append([round(x + ox, 2), round(-z - oz, 2)])
    routes.append(path)
atlas = json.loads((source / "texas.json").read_text())
heights = np.fromfile(source / "texas.bin", dtype="<i2").reshape(705, 449)[132:590, 145:304].copy()
buf = io.BytesIO()
Image.open(source / "texas.png").convert("RGB").save(buf, "JPEG", quality=96)
html = (folder / "atlas.html").read_text()
for name, txt in {
    "DATA": json.dumps({**atlas, "origin": [ox, oz]}, ensure_ascii=False).replace(
        "<", r"\u003c"
    ),
    "ROADS": json.dumps(routes, separators=(",", ":")),
    "OLD": (folder / "previous.json").read_text().strip(),
    "DEM": base64.b64encode(heights.tobytes()).decode(),
    "IMG": base64.b64encode(buf.getvalue()).decode(),
}.items():
    html = html.replace("__" + name + "__", txt)
(output / "Texas-Atlas.html").write_text(html)

proj = Transformer.from_crs(4326, 32614, always_xy=True)
a = np.array(proj.transform(-98.4936, 29.4241))
axis = (np.array(proj.transform(-96.797, 32.7767)) - a) / 14000
R = np.array([[axis[1], -axis[0]], axis])


def ll(x, y):
    return proj.transform(*(a + np.array([x, y]) @ R), direction="INVERSE")


def coords(points):
    return " ".join("{:.7f},{:.7f},0".format(*ll(x, y)) for x, y in points)


def tag(parent, typ, text=None, **attrs):
    el = ET.SubElement(parent, typ, attrs)
    if text != None:
        el.text = str(text)
    return el


def named(parent, typ, name):
    el = tag(parent, typ)
    tag(el, "name", name)
    return el


root = ET.Element(
    "kml",
    {
        "xmlns": "http://www.opengis.net/kml/2.2",
        "xmlns:gx": "http://www.google.com/kml/ext/2.2",
    },
)
doc = named(root, "Document", "Lone Star  /  Texas corridor")
tag(
    doc,
    "description",
    "FRA rail approximation • 2020 Census place centroids • Natural Earth roads and waterways • SRTM30 Plus • Approximate game geography",
)
view = tag(doc, "LookAt")
for attr, num in zip(
    ["longitude", "latitude", "range", "heading"], [*ll(0, 7000), 650000, 23]
):
    tag(view, attr, num)
for category, color in [
    ("i35", "ff42c5ff"),
    ("sh130", "ffdbff42"),
    ("rail", "ff9195ff"),
    ("extent", "ffffeacf"),
]:
    style = tag(doc, "Style", id=category)
    line = tag(style, "LineStyle")
    tag(line, "color", color)
    tag(line, "width", 2 if category == "extent" else 5)
for cat, color, scale, labels in [
    ("town", "ffe5f4ff", 0.48, 0),
    ("city", "ffe5f4ff", 0.8, 1),
    ("poi", "ffabff48", 0.85, 0.7),
]:
    style = tag(doc, "Style", id=cat)
    icon = tag(style, "IconStyle")
    tag(icon, "color", color)
    tag(icon, "scale", scale)
    tag(tag(icon, "Icon"), "href", cat + ".png")
    tag(tag(style, "LabelStyle"), "scale", labels)
border = [[-2500, -399], [2500, -399], [2500, 14190], [-2500, 14190]]
overlay = named(doc, "GroundOverlay", "Relief overlay • enable to compare")
tag(overlay, "visibility", 0)
tag(overlay, "color", "bfffffff")
tag(tag(overlay, "Icon"), "href", "relief.png")
tag(
    tag(overlay, "gx:LatLonQuad"),
    "coordinates",
    " ".join("{:.7f},{:.7f}".format(*ll(x, y)) for x, y in border),
)
folder = named(doc, "Folder", "Game roads and world bounds")
for points, style, name in zip(
    [*routes, border + [border[0]]],
    ["i35", "sh130", "i35", "rail", "rail", "rail", "rail", "extent"],
    [
        "I-35 and I-35E",
        "SH-130 • game bypass",
        "Temple road access",
        "Temple to San Antonio",
        "Temple to Dallas via Fort Worth",
        "Temple main",
        "Temple passing track",
        "Playable bounds",
    ],
):
    pm = named(folder, "Placemark", name)
    tag(pm, "styleUrl", "#" + style)
    l = tag(pm, "LineString")
    tag(l, "tessellate", 1)
    tag(l, "coordinates", coords(points))
hubs = [
    "Austin",
    "San Antonio",
    "Waco",
    "Dallas",
    "Fort Worth",
    "San Marcos",
    "Georgetown",
    "Temple",
    "Killeen",
    "New Braunfels",
    "Waxahachie",
    "Hillsboro",
]
with open(output / "Texas-Places.csv", "w", encoding="utf-8-sig") as f:
    w = csv.writer(f)
    w.writerow(
        [
            "Name",
            "Type",
            "Longitude",
            "Latitude",
            "Game X m",
            "Game Z m",
            "Source elevation m",
            "X studs",
            "Z studs",
        ]
    )
    for key, name in [
        ("poi", f"{len(atlas['poi'])} points of interest"),
        ("places", f"{len(atlas['places'])} Census places"),
    ]:
        folder = named(doc, "Folder", name)
        for label, t, x, y, lon, lat in atlas[key]:
            j, v = divmod(14208 - y, 32)
            i, u = divmod(x + 2528, 32)
            patch = heights[j : j + 2, i : i + 2].astype(float)
            h = round(float(np.array([32 - v, v]) @ patch @ [32 - u, u]) / 1024)
            w.writerow(
                [
                    label,
                    t,
                    lon,
                    lat,
                    x - ox,
                    -y - oz,
                    h,
                    round((x - ox) / 0.28),
                    round((-y - oz) / 0.28),
                ]
            )
            pm = named(folder, "Placemark", label)
            tag(
                pm,
                "description",
                f"{t} • Approx. ground elevation {h} m • Game X {x - ox} m, Z {-y - oz} m",
            )
            tag(
                pm,
                "styleUrl",
                "#" + ("poi" if key == "poi" else "city" if label in hubs else "town"),
            )
            tag(tag(pm, "Point"), "coordinates", f"{lon},{lat},0")
with zipfile.ZipFile(output / "Texas-Overlay.kmz", "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("doc.kml", ET.tostring(root, encoding="utf-8", xml_declaration=True))
    z.write(source / "texas.png", "relief.png")
    for cat in ["town", "city", "poi"]:
        im = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(im)
        if cat == "poi":
            d.polygon([(16, 1), (31, 16), (16, 31), (1, 16)], "white", "#142a2c", 3)
        else:
            d.ellipse((3, 3, 29, 29), "white", "#142a2c", 3)
        b = io.BytesIO()
        im.save(b, "PNG")
        z.writestr(cat + ".png", b.getvalue())
with zipfile.ZipFile(output / "Texas-Overlay.kmz") as z:
    kml = ET.fromstring(z.read("doc.kml"))
    print("Placemark count", len(kml.findall(".//{*}Placemark")), z.testzip())
    print([ll(*pt) for pt in border])
