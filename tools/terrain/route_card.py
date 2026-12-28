"""Draw the movie's eight viewing positions on the in-game relief map.

Uses an installed Chromium to typeset a PNG. The card contains original
in-engine captures. Camera positions and timestamps come from flight_path.gd.
"""
from argparse import ArgumentParser
import ast
import json
from pathlib import Path
from playwright.sync_api import sync_playwright
from base64 import b64encode

from film import ROOT, SETS, STREETS, RANGERS, FPS

# Pick one frame from each sequence so the route guide shows the landmark.
HERO = dict(road=0, ridge=65, river=43, scorch=28, capitol=65, fault=43, span=16, metro=33)
HERO.update(dict(mission=38, goods=31, lookout=27, grain=32, lift=36, packing=37, hotel=31, dealey=41,
                 brushy=26, elgin=32, radio=37, tower=30, pike=41, terraces=39, clinic=37, maize=44))
LEADERS = dict(goods=(-38,-39),lookout=(47,20),packing=(-25,44),hotel=(-58,-23),
               grain=(53,-54),dealey=(-44,-53),radio=(-42,-42),tower=(-31,39),pike=(60,-17))
PLACES = [
    ('San Antonio', 'San Antone', 13, -15), ('Austin', 'New Austin', 28, -26),
    ('Brazos Boneyard', 'Brazos Boneyard', 12, -17), ('Waco','Waco',12,25),
    ('Fort Worth','Fort Worth',-12,-18), ('San Marcos','San Marcos',12,27),
    ('Dallas','Dallas',-42,48)]
STYLE = """
@font-face{font-family:Atlas;src:url(__FONT__)}
*{box-sizing:border-box}
body{margin:0;width:2100px;background:#111c1d;color:#f9ecd4;font:25px Atlas}
main{padding:40px 48px 32px}
header,footer,section,sub,span{display:flex;align-items:center}
header,footer,sub{justify-content:space-between}
header{margin:0 0 28px}
h1{font:normal 69px/1.08 Georgia,serif;letter-spacing:-2px;margin:0}
b{color:#ffc366}
header b{display:block;letter-spacing:4px;font-size:21px;margin-bottom:5px}
header aside{font-size:24px;text-align:right;line-height:1.45;color:#bdc5b9}
section{gap:20px}
article{width:486px}
img{display:block;width:486px;height:273px;object-fit:cover}
sub{padding:11px 0 8px;font-size:25px;line-height:1.2}
sub b{display:inline-block;margin-right:12px}
small{color:#bcc6bd;font:20px monospace}
svg{margin:19px 0 28px;background:#364742;display:block}
path{fill:none;stroke-linejoin:round;stroke-linecap:round}
text{font:24px Atlas;fill:#fff0d1;paint-order:stroke;stroke:#142020;stroke-width:5px;stroke-linejoin:round}
.pin circle{fill:#10191b;stroke:#ffce78;stroke-width:3px}
.pin text{fill:#ffcf79;stroke:none;font-size:20px;text-anchor:middle;dominant-baseline:central}
footer{border-top:1px solid #55645d;padding-top:21px;margin-top:20px;color:#c8caba;font-size:22px}
i{width:46px;margin-right:14px;border-top:4px solid}
"""


def inline(file,mime='image/png'):
    return 'data:'+mime+';base64,'+b64encode(file.read_bytes()).decode()


def sheet(survey,folders,route="SHOTS"):
    # Use a larger-scale crop for the Austin supply lines. Project the
    # hillshade, camera pins, named places and vector roads together.
    focus = route == 'RANGERS'
    view = (-955.,5150.,3535.,1080) if focus else (-3460.,7759.,14589.,687)
    x0,z1,span,height = view
    ratio = 2004 / span

    def project(x,z):
        return (z1-z)*ratio,(x-x0)*ratio

    tours = {
        'SHOTS': (SETS,'Texas corridor','San Antone to Dallas','14.6 km corridor'),
        'STREETS': (STREETS,'City streets','San Antone to Dallas','8 neighbourhoods'),
        'RANGERS': (RANGERS,'Ranger territory','New Austin and the supply roads','8 stops')
    }
    shots_in_order,heading,subtitle,coverage = tours[route]
    atlas = json.loads((survey/'roads.json').read_text())
    gd = (ROOT/'src/world/flight_path.gd').read_text()
    shots = ast.literal_eval(gd.split('const '+route+' := ')[1].split('\n}')[0]+'\n}')
    font = inline(ROOT/'src/addons/phantom_camera/fonts/Nunito-Black.ttf','font/ttf')
    markup = STYLE.replace('__FONT__',font)
    captions = []
    scale = []
    map_image = inline(ROOT/'src/world/corridor_relief.png')
    right,top = project(-3460,-6830)
    layers = [f'<image href="{map_image}" width="{5000*ratio}" height="{14589*ratio}" preserveAspectRatio="none" transform="translate({right} {top}) rotate(90)"/>']
    for code,color,name in [('i35','#ffb745','I-35'),('branches','#74ddd1','Spurs'),('rail','#ffae92','Rail')]:
        scale.append(f'<span><i style="color:{color}"></i>{name}</span>')
        for lane,points in atlas['roads'].items():
            kind = 'i35' if lane=='i35' else 'rail' if lane.startswith('rail') else 'branches'
            if kind!=code:
                continue
            vertices = ' L'.join('%.1f %.1f'%project(*v) for v in points[::3]+points[-1:])
            for tint,w in [('#1c2626',6 if lane=='i35' else 4),(color,3.8 if lane=='i35' else 2.2)]:
                layers.append(f'<path d="M{vertices}" stroke="{tint}" stroke-width="{w}"/>')
    # Keep the same town centres as the playable map.
    entries = json.loads((ROOT/'src/world/texas.json').read_text())['places']
    places = {row[0]:(row[2]-960,7360-row[3]) for row in entries}
    places['Brazos Boneyard'] = (0,0)
    places["East Watch"] = (244,3347)
    towns = [("East Watch","East Watch",12,27)] if focus else PLACES
    for key,title,dx,dy in towns:
        x,z = places[key]
        a,b = project(x,z)
        anchor = 'end' if dx<0 else 'start'
        layers.append(f'<circle cx="{a}" cy="{b}" r="6" fill="#ffefd1" stroke="#111c1d" stroke-width="2"/>')
        layers.append(f'<text x="{a+dx}" y="{b+dy}" text-anchor="{anchor}">{title}</text>')
    frames = 0
    for i,key in enumerate(shots_in_order,1):
        title,count,_,start,control,end,*_ = shots[key]
        x,z = [(start[c]+2*control[c]+end[c])/4 for c in (0,2)]
        a,b = project(x,z)
        if key in LEADERS or a>1984 or b>height-20:
            offset = LEADERS.get(key,(-38,-18) if a>1984 else (31,-35))
            u = max(21, min(2004 - 21, a + offset[0]))
            v = max(21, min(height - 21, b + offset[1]))
            layers.append(f'<path d="M{a} {b}L{u} {v}" stroke="#ffce78" stroke-width="3"/>')
            layers.append(f'<circle cx="{a}" cy="{b}" r="4.5" fill="#ffce78"/>')
            a,b = u,v
        layers.append(f'<g transform="translate({a} {b})" class="pin"><circle r="17"/><text>{i:02d}</text></g>')
        file = f'{key}-{HERO[key]:04d}.png'
        path = next((d/file for d in folders if (d/file).is_file()),None)
        if not path:
            raise FileNotFoundError(file)
        time = frames/FPS
        captions.append(f'<article><img src="{inline(path)}"><sub><span><b>{i:02d}</b>{title}</span><small>{int(time//60):02d}:{time%60:04.1f}</small></sub></article>')
        frames += count
    # The corridor's longitudinal axis points 23 degrees east of grid north.
    layers.append("""<g transform="translate(1940,64)">
    <circle r="41" fill="#10191be0" stroke="#e4c294" stroke-width="2"/>
    <path d="M-22 -8L29 0L-22 8L-5 0Z" fill="#ffbf5b" style="fill:#ffcd77" transform="rotate(-23)"/>
    <text y="-16" x="-12" text-anchor="middle" style="font-size:16px">N</text></g>""")
    return f"""<!doctype html><meta charset="utf-8"><style>{markup}</style><main>
    <header><div><b>LONE STAR &nbsp; / &nbsp; WORLD FLYTHROUGH</b><h1>{heading}</h1></div>
    <aside>{subtitle}<br>{coverage} &nbsp; · &nbsp; {frames/FPS:.0f} seconds</aside></header>
    <section>{''.join(captions[:4])}</section>
    <svg width="2004" height="{height}" viewBox="0 0 2004 {height}">{''.join(layers)}</svg>
    <section>{''.join(captions[4:])}</section>
    <footer>{''.join(scale)}<span>Camera locations &nbsp; 01–08</span>
    <span><i style="width:{ratio*(250 if focus else 1000)}px;color:#efe6cc"></i>{"250 m" if focus else "1 km"}</span><span>20 m contours</span></footer></main>"""


def main(args):
    with sync_playwright() as engine:
        browser = engine.chromium.launch(executable_path=args.browser)
        page = browser.new_page(viewport={'width':2100,'height':1200})
        page.set_content(sheet(args.survey,args.folders,args.tour),timeout=90000)
        page.wait_for_function('() => document.fonts.status==="loaded" && Array.from(document.images).every(el=>el.complete && el.naturalWidth>0)')
        page.screenshot(path=str(args.output),full_page=True,timeout=60000)
        browser.close()


if __name__=='__main__':
    p = ArgumentParser(description=__doc__)
    p.add_argument('survey',type=Path)
    p.add_argument('output',type=Path)
    p.add_argument('folders',nargs='+',type=Path)
    route = p.add_mutually_exclusive_group()
    p.set_defaults(tour='SHOTS')
    route.add_argument('--cities',dest='tour',action='store_const',const='STREETS')
    route.add_argument('--rangers',dest='tour',action='store_const',const='RANGERS')
    p.add_argument('--browser',help='Path to the Chromium executable')
    main(p.parse_args())
