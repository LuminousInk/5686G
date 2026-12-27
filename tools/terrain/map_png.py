"""High-resolution field map from the game terrain, corridors and sector index."""
from argparse import ArgumentParser
from base64 import b64encode
from html import escape
from io import BytesIO
import json
from pathlib import Path

import numpy as np
from playwright.sync_api import sync_playwright
from relief_map import ROOT, relief
from route_card import inline

# The leader lines stay anchored to the centre of each site in sector_index.
# Offsets are in display pixels so neighbouring pairs never obscure a road.
LABELS = {
    'boneyard': ('Brazos Boneyard',47,-158), 'belton': ('Belton Dam',-49,-58),
    'waco_bridge': ('Waco Bridge',-41,-62), 'fort_hood': ('Fort Hood',51,78),
    'capitol': ('New Austin',-42,-68), 'wattz': ('Wattz Taylor Mega-Fab',39,64),
    'mart': ('Round Rock',-38,-74), 'cavern': ('Inner Space Cavern',30,-179),
    'cota': ('Circuit of the Americas',-35,67), 'poseidon': ('Poseidon Refinery',48,-63),
    'eden': ('Canyon Dam  ·  Vault 25',48,-63), 'gruene': ('Gruene Hall',-41,82),
    'mission': ('Mission San José',46,74), 'river_walk': ('San Antone',39,-67),
    'nukees': ('Nuk-ee’s',-43,-66), 'stockyards': ('Fort Worth Stockyards',-54,102),
    'comanche_peak': ('Comanche Peak',49,2), 'paluxy': ('Paluxy Canyon',-47,3),
    'carswell': ('Carswell Crater',-36,50), 'robco': ('RobCo Dome',-46,-51),
    'dealey': ('Dallas  ·  Dealey Crater',-54,100), 'sunset': ('Sunset Service',45,92)
}
REGIONS = [('CRIMSON HOLLOW',540,495),('BRAZOS SCORCH',1050,1259),
           ('BALCONES BLACKTOP',1170,308),('CENTRAL IRON BELT',2003,490),
           ('CHALK BASIN',2625,264),('GLOWING METROPLEX',3310,1099)]
PLATE = (3880,1330)
INK = '#111c1d'
CREAM = '#fff0d3'
GOLD = '#ffbf55'
MINT = '#88e2ce'
RIVER = '#65c3e2'
RAIL = '#f2bfa6'


def xy(x,z):
    return (7759-z)*PLATE[0]/14589,(x+3460)*PLATE[1]/5000


def routes(lines):
    def path(d,color,w,dash=''):
        paths.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {dash}/>')
    paths = []
    for x,z,_ in lines['rivers']:
        dx = np.arange(-370,371,4)
        u = np.clip((abs(dx)-42)/118,0,1)
        ys = z+(42*np.sin(dx*.014)+7*np.sin(dx*.039))*u*u*(3-2*u)
        d = 'M'+' L'.join('%.1f %.1f'%xy(x+t,y) for t,y in zip(dx,ys))
        path(d,'#20454e',12)
        path(d,RIVER,7)
    for key in ['chalk','nw','se','sw','sh130','access','rail_south','rail_north','i35']:
        road = lines['roads'][key]
        d = 'M'+' L'.join('%.1f %.1f'%xy(*p) for p in road[::2]+road[-1:])
        color = GOLD if key=='i35' else RAIL if key.startswith('rail') else MINT
        w = 8 if key=='i35' else 5
        path(d,INK,w+4)
        path(d,color,w,'stroke-dasharray="10 9"' if color==RAIL else '')
    return ''.join(paths)


def labels(sites):
    tags = []
    for name,x,y in REGIONS:
        tags.append(f'<text class="region" x="{x}" y="{y}">{name}</text>')
    for key,(name,dx,dy) in LABELS.items():
        x,y = xy(*sites[key])
        anchor = 'start' if dx>0 else 'end'
        inset = dx-14 if dx>0 else dx+14
        hue = MINT if key=='sunset' else '#ffcf74'
        tags.append(f'''<g transform="translate({x:.2f} {y:.2f})">
          <path d="M0 0L{inset} {dy}" stroke="{INK}" stroke-width="7"/>
          <path d="M0 0L{inset} {dy}" stroke="{hue}" stroke-width="3"/>
          <circle r="12" fill="{hue}" stroke="{INK}" stroke-width="5"/>
          <text class="site" text-anchor="{anchor}" x="{dx}" y="{dy+11}">{escape(name)}</text>
        </g>''')
    return ''.join(tags)


def legend():
    marks = []
    for i,(title,color) in enumerate([('I-35',GOLD),('Spurs',MINT),('Rail',RAIL),('Rivers',RIVER)]):
        dots = 'stroke-dasharray="13 9"' if color==RAIL else ''
        marks.append(f'<g transform="translate({i*269},0)"><path d="M0 0H93" stroke="{color}" stroke-width="7" {dots}/><text x="120" y="12">{title}</text></g>')
    for i,(hex_color,h) in enumerate(zip(['273c40','485654','6a715e','918762','b58d5c','c38254','b56942','d89f68','f1d8a6'],[-75,-35,-20,0,28,53,90,129,180])):
        marks.append(f'<g transform="translate({1370+i*129},0)"><rect y="-19" width="129" height="32" fill="#{hex_color}"/><text x="64" y="59" text-anchor="middle">{h}</text></g>')
    return ''.join(marks)


def draw(work):
    font = inline(ROOT/'src/addons/phantom_camera/fonts/Nunito-Black.ttf','font/ttf')
    data = json.loads((ROOT/'content/zones/sector_index.json').read_text())
    sites = {site['id']:site['xz'] for site in data['sectors']}
    sites['sunset'] = [-299,1598]
    raw = BytesIO()
    relief(width=PLATE[1],height=PLATE[0]).save(raw,format='PNG')
    png = b64encode(raw.getvalue()).decode()
    layers = routes(json.loads((work/'roads.json').read_text()))
    return f"""<!doctype html><meta charset="UTF-8"><style>
    @font-face{{font-family:Atlas;src:url({font})}}*{{margin:0}}
    svg{{display:block;background:{INK};font:32px Atlas;fill:{CREAM}}}
    .small{{letter-spacing:6px;font-size:29px;fill:#ffcb73}}
    .title{{font:105px Georgia,serif;letter-spacing:-2px}}
    .region,.site{{paint-order:stroke;stroke:#161c1cee;stroke-width:9;stroke-linejoin:round;font-size:37px}}
    .region{{text-anchor:middle;letter-spacing:7px;fill:#f6e6c5;font-size:30px;stroke-width:6;opacity:.76}}
    </style><svg width="4096" height="1866" viewBox="0 0 4096 1866">
    <g transform="translate(108,0)">
    <text class="small" y="77">★   LONE STAR     /     TERRAIN MAP</text>
    <text class="title" x="-3" y="186">Texas corridor</text>
    <g text-anchor="end"><text x="3658" y="112" style="font-size:46px">San Antone to Dallas</text>
    <text x="3658" y="171" fill="#c9c9b9">14.6 × 5.0 km   ·   20 m contours</text></g>
    <g transform="translate(3794,121)"><circle r="79" fill="none" stroke="#b69c6e" stroke-width="3"/>
    <path d="M-48 -17L54 0L-48 17L-23 0Z" transform="rotate(-23)" fill="#ffca72"/>
    <text text-anchor="middle" x="-17" y="-28" fill="#ffca72" style="font-size:29px">N</text></g>
    <g transform="translate(0,246)">
    <image href="data:image/png;base64,{png}" width="1330" height="3880" preserveAspectRatio="none" transform="translate(3880 0) rotate(90)"/>
    {layers}{labels(sites)}
    <rect width="3880" height="1330" fill="none" stroke="#b9a276" stroke-width="2"/>
    </g>
    <g transform="translate(0,1727)">
    <text class="small" y="-69">ROUTES</text><text class="small" x="1370" y="-69">HEIGHT ABOVE BRAZOS BONEYARD  /  M</text>
    <text class="small" x="3008" y="-69">DISTANCE</text>
    {legend()}
    <path d="M3010 -19V6H3808V-19 M3276 -19V6 M3542 -19V6" fill="none" stroke="#fbe4bc" stroke-width="6"/>
    <text x="3001" y="59">0</text><text x="3267" y="59">1</text><text x="3533" y="59">2</text><text x="3799" y="59">3 km</text>
    </g></g></svg>"""


def main(args):
    source = draw(args.survey)
    with sync_playwright() as pw:
        b = pw.chromium.launch(executable_path=args.browser)
        page = b.new_page(viewport={'width':4096,'height':1866},offline=True)
        page.set_content(source,timeout=180000)
        page.wait_for_function("() => document.fonts.status==='loaded'")
        page.screenshot(path=str(args.output),timeout=180000)
        b.close()


if __name__=='__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('survey',type=Path)
    parser.add_argument('output',type=Path)
    parser.add_argument('--browser')
    main(parser.parse_args())
