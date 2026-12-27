"""Make the offline collection guide from measured in-game camera targets."""
from argparse import ArgumentParser
from base64 import b64encode
from collections import defaultdict
from html import escape
from io import BytesIO
import json
from pathlib import Path

import numpy as np
from playwright.sync_api import sync_playwright

from map_png import CREAM, GOLD, INK, MINT, RAIL, ROOT, inline, relief, routes, xy

# Type sits off the road and is linked to the midpoint of each set of stops.
# Positions are in map pixels in this 3880 × 1330 east-down projection.
ANCHORS = {
    "San Antone Mission": (64, 468),
    "Guadalupe landing": (68, 1080),
    "Gruene Hall": (606, 989),
    "Eden": (697, 515),
    "Circuit of the Americas": (775, 1231),
    "New Austin": (879, 683),
    "Round Rock": (1225, 460),
    "Wattz": (1622, 1214),
    "Sunset Service": (1674, 620),
    "Brazos Boneyard": (2114, 1138),
    "Fort Hood": (2307, 662),
    "Paluxy Canyon": (2419, 290),
    "Nuk-ee’s": (2997, 538),
    "Carswell": (3261, 86),
    "Fort Worth Stockyards": (3192, 381),
    "Dealey Plaza": (3434, 842),
}
EQUIPPED = {6: "Ember", 7: "Rattler", 18: "Sundog", 11: "Arcwell", 9: "Zenith"}
WIDTH, HEIGHT = 4096, 3540


def collect(manifest):
    items = json.loads(manifest.read_text())
    if set(items) != {f"field{i:02d}" for i in range(1, 82)}:
        raise ValueError("The wall map requires a full 81-model field index")
    groups = defaultdict(list)
    for key, row in sorted(items.items()):
        groups[row["location"]].append((int(key[-2:]), row))
    if groups.keys() != ANCHORS.keys():
        raise ValueError("Check the location labels against field_lens.gd")
    return groups


def badge(x, y, code):
    return (f'<circle cx="{x}" cy="{y}" r="29" fill="{GOLD}"/>'
            f'<text x="{x}" y="{y+12}" text-anchor="middle" font-size="35" '
            f'fill="{INK}">{code}</text>')


def stops(groups):
    leaders, blocks, rows = [], [], []
    heights = [0] * 4
    for i, (site, (bx, by)) in enumerate(ANCHORS.items()):
        name = escape(site)
        code = chr(i+65)
        targets = [xy(r["aim"][0], r["aim"][2]) for _, r in groups[site]]
        x, y = np.mean(targets, axis=0).round().astype(int)
        cx = bx + 29
        # Angle in to each point, leaving the end of the line clear of type.
        d = f"M{cx} {by} L{cx} {int((by+y)*.5)} L{x} {y}"
        leaders.append(f'<path d="{d}" stroke="{INK}" stroke-width="11" fill="none"/>'
                       f'<path d="{d}" stroke="{GOLD}" stroke-width="5" fill="none"/>'
                       f'<circle cx="{x}" cy="{y}" r="13" stroke="{INK}" stroke-width="6" fill="{GOLD}"/>')
        blocks.append(f'<g class="call" transform="translate({bx},{by})">'
                      f'<rect x="-10" y="-38" height="76" rx="38" fill="{INK}" fill-opacity=".94"/>'
                      + badge(29, 0, code) +
                      f'<text class="place" x="77" y="14" font-size="39">{name}</text></g>')
        col = 0 if i < 6 else 1 if i < 9 else 2 if i < 12 else 3
        tx, ty = col*987, heights[col]
        count = len(groups[site])
        rows.append(f'<g transform="translate({tx} {ty})">' + badge(29, 29, code)
                    + f'<text x="82" y="43" font-size="40">{name}</text>'
                    f'<text x="902" y="41" text-anchor="end" class="count">{count:02d}</text>'
                    '<path d="M0 76H905" stroke="#4c625e" stroke-width="2"/>')
        for line, (slot, row) in enumerate(groups[site]):
            h = 122 + 45*line
            rows.append(f'<text y="{h}" x="7" fill="{GOLD}" font-size="31">#{slot:02d}</text>'
                        f'<text y="{h}" x="108" font-size="35" fill="#e3ece3">{escape(row["title"])}</text>')
            if slot in EQUIPPED:
                rows.append(f'<text x="902" y="{h}" class="link">{EQUIPPED[slot]}</text>')
        rows.append('</g>')
        heights[col] += 126 + 45*count
    return ''.join(leaders+blocks), ''.join(rows), heights


def draw(survey, groups):
    labels, index, heights = stops(groups)
    font = inline(ROOT/'src/addons/phantom_camera/fonts/Nunito-Black.ttf', 'font/ttf')
    raw = BytesIO()
    relief(width=1330, height=3880).save(raw, format='PNG')
    image = b64encode(raw.getvalue()).decode()
    lines = routes(json.loads((survey/'roads.json').read_text()))
    return f"""<!doctype html><meta charset="UTF-8"><style>
    @font-face{{font-family:Atlas;src:url({font})}} *{{margin:0}}
    svg{{display:block;background:{INK};font-family:Atlas,sans-serif;fill:{CREAM}}}
    .eyebrow{{font-size:31px;fill:{GOLD};letter-spacing:5px}}
    .count{{fill:#a3beba;font-size:32px}}
    .link{{fill:{MINT};font-size:30px;text-anchor:end}}
    .book{{font:43px Georgia,'Liberation Serif',serif}}
    .guide{{fill:#e3ece3;font-size:34px}}
    </style>
    <svg width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}">
    <g transform="translate(108,0)">
    <text class="eyebrow" y="76">★   LONE STAR     /     LOCAL MODELS</text>
    <text x="-3" y="194" style="font:110px Georgia,serif;letter-spacing:-2px">The collection in Texas</text>
    <g text-anchor="end"><text x="3654" y="111" font-size="52">81 models   /   16 locations</text>
    <text x="3654" y="171" class="count">San Antone to Dallas    ·    14.6 km</text></g>
    <g transform="translate(3794 121)"><circle r="79" fill="none" stroke="#b69c6e" stroke-width="3"/>
    <path d="M-48 -17L54 0L-48 17L-23 0Z" transform="rotate(-23)" fill="{GOLD}"/>
    <text text-anchor="middle" x="-17" y="-28" fill="{GOLD}" font-size="30">N</text></g>
    <g transform="translate(0 246)">
    <image href="data:image/png;base64,{image}" width="1330" height="3880" preserveAspectRatio="none"
    transform="translate(3880 0) rotate(90)"/>{lines}{labels}
    <rect width="3880" height="1330" fill="none" stroke="#b9a276" stroke-width="2"/>
    </g>
    <g transform="translate(0 1651)" class="guide">
    <path d="M0 0H88" stroke="{GOLD}" stroke-width="9"/><text x="113" y="12">I-35</text>
    <path d="M290 0H378" stroke="{MINT}" stroke-width="6"/><text x="401" y="12">Other roads</text>
    <path d="M753 0H841" stroke="{RAIL}" stroke-width="6" stroke-dasharray="12 8"/>
    <text x="866" y="12">Railway</text>
    <text x="1357" y="12" class="count">One stop per model   ·   20 m contours</text>
    <path d="M2991 -9V6H3789V-9 M3257 -9V6 M3523 -9V6" fill="none" stroke="#fbe4bc" stroke-width="5"/>
    <text x="3822" y="12" text-anchor="start" font-size="28">3 km</text></g>
    <path d="M0 1724H3880" stroke="#57726a" stroke-width="2"/>
    <g transform="translate(0 1781)">{index}
    <g transform="translate(1974 {heights[2]+15})">
    <rect rx="18" width="905" height="254" fill="#1e3534"/>
    <text x="36" y="65" class="eyebrow">IN YOUR HANDS</text>
    <text x="36" y="127" class="guide">Names in <tspan fill="{MINT}">teal</tspan> show which weapons</text>
    <text x="36" y="174" class="guide">use these models. Press 1–5 on foot</text>
    <text x="36" y="221" class="guide">to equip them.</text></g>
    <g transform="translate(2961 {heights[3]+15})">
    <rect rx="18" width="905" height="385" fill="#1e3534"/>
    <text x="36" y="65" class="eyebrow">FIND A MODEL</text>
    <text x="36" y="127" class="guide">Choose Local Models, then Find a model.</text>
    <text x="36" y="174" class="guide">Type the number, including the # sign.</text>
    <text x="36" y="221" class="guide">Press Enter to visit that spot.</text>
    <text x="36" y="292" class="guide">G advances. Shift+G goes back.</text>
    <text x="36" y="339" class="guide">B returns to the list.</text>
    </g></g>
    <path d="M0 3455H3880" stroke="#57726a" stroke-width="2"/>
    <text y="3510" class="count">Locations come from the in-game model finder.</text>
    <text x="3880" y="3510" text-anchor="end" class="eyebrow">TEXAS FIELD GUIDE   /   01</text>
    </g></svg>"""


def render(args):
    doc = draw(args.survey, collect(args.manifest))
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=args.browser)
        page = browser.new_page(viewport={'width': WIDTH, 'height': HEIGHT}, offline=True)
        page.set_content(doc, timeout=120000)
        page.evaluate('document.fonts.ready')
        page.evaluate("""() => document.querySelectorAll('.call').forEach(g => {
          const w = g.querySelector('.place').getComputedTextLength();
          g.querySelector('rect').setAttribute('width', w + 116);
        })""")
        page.screenshot(path=str(args.output), timeout=120000)
        browser.close()


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('survey', type=Path)
    parser.add_argument('manifest', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--browser')
    render(parser.parse_args())
