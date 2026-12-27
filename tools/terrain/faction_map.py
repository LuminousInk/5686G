"""Print the faction layer from the same zone keys as the in-game atlas."""
from argparse import ArgumentParser
from base64 import b64encode
from html import escape
from io import BytesIO
import json
from math import hypot
from pathlib import Path

from playwright.sync_api import sync_playwright
from map_png import CREAM, GOLD, INK, MINT, ROOT, inline, relief, routes, xy

# Coordinates of the type, never the pins. X is positive for text on the left.
TALL = {
    'dealey':(-1090,78), 'stockyards':(62,314), 'nukees':(60,615),
    'fort_hood':(-1198,670), 'boneyard':(62,1244), 'wattz':(-988,1433),
    'capitol':(62,1848), 'eden':(62,2220), 'poseidon':(-1116,2393),
    'mission':(62,2579)
}
WIDE = {
    'mission':(61,466), 'poseidon':(348,1195), 'eden':(618,204),
    'capitol':(965,585), 'wattz':(1200,1227), 'boneyard':(1787,600),
    'fort_hood':(2418,1122), 'nukees':(2548,302), 'stockyards':(3010,117),
    'dealey':(3278,870)
}
ROLE = {'enemy':'Horde stronghold','home':'Player base','ally':'Alliance base','independent':'Independent power'}
SUBS = {'dealey':'Dallas  ·  Dealey Crater','stockyards':'Fort Worth Stockyards',
        'nukees':'Nuk-ee’s  ·  Hillsboro','fort_hood':'Fort Hood–Waco',
        'boneyard':'Your rail yard  ·  Temple','wattz':'Taylor Mega-Fab',
        'capitol':'New Austin  ·  State Capitol','eden':'Vault 25  ·  Canyon Dam',
        'poseidon':'Poseidon Refinery','mission':'Mission San José  ·  San Antone'}


def atlas():
    config = json.loads((ROOT/'src/world/faction_sites.json').read_text())
    zones = json.loads((ROOT/'content/zones/sector_index.json').read_text())['sectors']
    sites = {z['id']:z['xz'] for z in zones}
    pairs = json.loads((ROOT/'content/factions/rivalries.json').read_text())['pairs']
    rivals = {a:b for p in pairs for a,b in (p,p[::-1])}
    assert {f['hq'] for f in config} == TALL.keys() == WIDE.keys()
    for f in config:
        loc = sites[f['hq']]
        f.update(xz=loc,km=round(hypot(*loc)/1000,1),rival=rivals.get(f['id']),
                 nearby=[dict(id=k,xz=sites[k],label=v) for k,v in f['sites'].items()])
    return config


def pin(x,y,role,color,radius=29):
    attrs = f'fill="{color}" stroke="{INK}" stroke-width="4"'
    if role == 'home':
        mark = f'<path d="M0 -34 9 -11 34 -10 14 6 20 31 0 16 -20 31 -14 6 -34 -10 -9 -11Z" {attrs}/>'
    elif role == 'enemy':
        mark = f'<path d="M0 -32 32 0 0 32 -32 0Z" {attrs}/><path d="M-10 -10L10 10M10 -10L-10 10" stroke="{INK}" stroke-width="6"/>'
    elif role == 'independent':
        mark = f'<rect x="-24" y="-24" height="48" width="48" {attrs}/><path d="M-13 0H13M0 -13V13" stroke="{INK}" stroke-width="7"/>'
    else:
        mark = f'<circle r="26" {attrs}/><circle r="11" fill="{INK}"/>'
    return f'<g transform="translate({x} {y}) scale({radius/29})"><circle r="36" fill="{INK}" stroke="{color}" stroke-width="3"/>{mark}</g>'


def labels(config,tall):
    leaders,points,boxes = [],[],[]
    for f in config:
        loc,c = f['hq'],f['color']
        ax,by = (TALL if tall else WIDE)[loc]
        a,b = xy(*f['xz'])
        x,y = (455+b*930/1330, (3880-a)*930/1330) if tall else (a,b)
        name = {'mission': 'Order of the Ashen Rose','wattz':'Wattz Consumer Electronics'}.get(loc,f['short'])
        sub = SUBS[loc]
        meta = ROLE[f['role']].upper()
        if loc!='boneyard':
            meta = ('HOSTILE' if loc=='dealey' else 'INDEPENDENT' if loc=='fort_hood' else 'ALLIANCE HQ') + f'   /   {f["km"]:.1f} KM'
        if not tall:
            sub = {'mission':'Mission San José','capitol':'New Austin Capitol','eden':'Vault 25 · Canyon Dam',
                   'boneyard':'Your rail yard','nukees':'Nuk-ee’s · Hillsboro'}.get(loc, sub)
        tx = abs(ax)
        tid = f't-{loc}'
        boxes.append(f'''<g class="badge" id="{tid}" transform="translate({tx} {by})">
          <rect x="-23" y="{-91 if tall else -78}" height="{191 if tall else 156}" rx="14" fill="{INK}" fill-opacity=".95"/>
          <text y="{-46 if tall else -40}" class="meta" fill="{c}">{meta}</text>
          <text y="{19 if tall else 13}" class="faction">{escape(name)}</text>
          <text y="{74 if tall else 57}" class="loc">{escape(sub)}</text></g>''')
        leaders.append(f'<path class="lead" data-tip="{tid}" data-x="{x}" data-y="{y}" stroke="{INK}" stroke-width="16"/><path stroke="{c}" stroke-width="6"/>')
        points.append(pin(x,y,f['role'],c,30 if tall else 26))
    return ''.join(leaders+boxes+points)


FIT = """()=>{for(const line of document.querySelectorAll('.lead')){
    const g=document.getElementById(line.dataset.tip), rect=g.querySelector('rect');
    let w=Math.max(...[...g.querySelectorAll('text')].map(t=>t.getComputedTextLength()))+46;
    const shift=g.transform.baseVal.getItem(0).matrix;
    if (shift.e+w-23>window.innerWidth-46) shift.e=window.innerWidth-w-23;
    rect.setAttribute('width',w);
    const x=+line.dataset.x, y=+line.dataset.y;
    let dx=Math.max(shift.e-18,Math.min(shift.e+w-28,x)), dy=shift.f;
    if(Math.abs(y-dy)>120) dx=Math.max(shift.e,Math.min(shift.e+w-46,x));
    let d='M'+x+','+y+'L'+dx+','+dy;
    line.setAttribute('d',d);line.nextElementSibling.setAttribute('d',d)
    }}"""


def draw(config,image,layers,tall):
    width,height = (1840,3320) if tall else (4096,1930)
    font = inline(ROOT/'src/addons/phantom_camera/fonts/Nunito-Black.ttf','font/ttf')
    tx,ty = (0,329) if tall else (108,270)
    transform = 'translate(455 0) scale(.69924812)' if tall else ''
    orient = 'translate(0 3880) rotate(-90)' if tall else ''
    img = '' if tall else 'translate(3880 0) rotate(90)'
    title = 'Factions of Texas'
    details = 'Distances from Brazos Boneyard' if tall else '7 alliance bases   ·   2 other powers   ·   Your rail yard'
    size = 53 if tall else 45
    legend = []
    for i,(role,ink) in enumerate([('ally',GOLD),('independent','#93C9FF'),('enemy','#FF8464'),('home','#FFF1BD')]):
        ex = [80,518,1081,1523][i] if tall else [147,820,1669,2471][i]
        legend.append(pin(ex,0,role,ink,21 if tall else 25)+f'<text x="{ex+50}" y="14">{ROLE[role]}</text>')
    decoration = f'''<text x="{width-192}" y="102" class="meta" fill="{GOLD}">N</text>
        <path d="M0 -65 25 52 0 34 -25 52Z" transform="translate({width-139} 157) rotate({-23 if tall else 67})" fill="{GOLD}"/>
        <circle cx="{width-139}" cy="157" r="89" fill="none" stroke="{GOLD}" stroke-width="2"/>'''
    footer = f'''<text x="{74 if tall else 107}" y="{height-65}" fill="#c9d8cc" font-size="{37 if tall else 40}">{'I-35 in gold   ·   Straight-line distances from your yard   ·   14.6 km corridor' if tall else 'I-35 in gold     /     Distances measured in a straight line from Brazos Boneyard     /     San Antone on the left, Dallas on the right'}</text>'''
    return f'''<!doctype html><meta charset="UTF-8"><style>
    @font-face{{font-family:Atlas;src:url({font})}}*{{margin:0}}
    svg{{display:block;background:{INK};font:{36 if tall else 45}px Atlas;fill:{CREAM}}}
    .meta{{font-size:{27 if tall else 24}px;letter-spacing:3px}}
    .faction{{font-size:{size}px;letter-spacing:-1.1px}}
    .loc{{font-size:{42 if tall else 34}px;fill:#d1ddd1}}
    </style><svg width="{width}" height="{height}" viewBox="0 0 {width} {height}">
    <defs><linearGradient id="side"><stop stop-color="{INK}"/><stop offset=".16" stop-color="{INK}" stop-opacity="0"/>
    <stop offset=".84" stop-color="{INK}" stop-opacity="0"/><stop offset="1" stop-color="{INK}"/></linearGradient></defs>
    <text x="{74 if tall else 108}" y="82" fill="{GOLD}" style="font-size:38px;letter-spacing:7px">★   LONE STAR   /   I-35</text>
    <text x="{70 if tall else 104}" y="{232 if tall else 205}" style="font:125px Georgia,serif;letter-spacing:-3px">{title}</text>
    {'' if tall else f'<text x="3648" y="178" text-anchor="end" font-size="49">{details}</text>'}
    {decoration}
    <g transform="translate({tx} {ty})"><g transform="{transform}">
    <image href="data:image/png;base64,{image}" width="1330" height="3880" preserveAspectRatio="none" transform="{img}"/>
    {'<rect width="1330" height="3880" fill="url(#side)"/>' if tall else ''}
    <g transform="{orient}" fill="none">{layers}</g></g>
    {labels(config,tall)}</g>
    <g transform="translate(0 {height-170})">{''.join(legend)}</g>{footer}</svg>''',width,height


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('survey',type=Path)
    cli.add_argument('output',type=Path)
    cli.add_argument('--browser')
    args = cli.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    config = atlas()
    raw = BytesIO()
    relief(width=1330,height=3880).save(raw,format='PNG')
    image = b64encode(raw.getvalue()).decode()
    layers = routes(json.loads((args.survey/'roads.json').read_text()))
    with sync_playwright() as engine:
        browser = engine.chromium.launch(executable_path=args.browser)
        for tall in (True,False):
            src,w,h = draw(config,image,layers,tall)
            page = browser.new_page(viewport=dict(width=w,height=h),offline=True)
            page.set_content(src,timeout=180000)
            page.evaluate('document.fonts.ready')
            page.evaluate(FIT)
            out = args.output/('Factions.png' if tall else 'Factions-Wide.png')
            page.screenshot(path=str(out),timeout=180000)
            print(out,page.locator('.badge').count())
            page.close()
        browser.close()


if __name__=='__main__':
    main()
