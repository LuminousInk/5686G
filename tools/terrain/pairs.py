"""Lay out ungraded native captures in pairs for a phone, tablet or desktop."""
from html import escape
from pathlib import Path

from playwright.sync_api import sync_playwright
from film import ROOT
from route_card import inline


CSS = """
@font-face{font-family:Map;src:url(FONT)}
*{box-sizing:border-box}
body{background:#101a1b;color:#fff1d8;margin:0;padding:32px 42px;width:2052px;font:22px Map}
header,section,footer,div{display:flex;align-items:baseline;justify-content:space-between}
header{margin-bottom:20px;border-bottom:1px solid #677060;padding-bottom:19px}
h1{font:normal 52px Georgia;margin:0}
header span,section span{color:#ffc478;letter-spacing:3px;font-size:20px}
article{margin-bottom:24px}
img{display:block;width:976px;height:549px}
div{margin-bottom:8px}
b{font-size:25px}
i{font-style:normal;color:#b8c6be;margin-right:20px}
small{color:#b8c6be;font-size:21px}
footer{font-size:19px;color:#bac9c6;margin-top:28px}
"""


def render(views, target: Path, executable=None):
    """Export sheets of at most three viewpoints, with a shared camera per row."""
    sets = [views[i:i+3] for i in range(0, len(views), 3)]
    font = inline(ROOT/'src/addons/phantom_camera/fonts/Nunito-Black.ttf', 'font/ttf')
    css = CSS.replace('FONT', font)
    with sync_playwright() as engine:
        browser = engine.chromium.launch(executable_path=executable)
        page = browser.new_page(viewport={'width': 2052, 'height': 900}, offline=True)
        for i, group in enumerate(sets):
            sections = []
            for n, (_, region, place, before, after) in enumerate(group):
                sections.append(f'''<article>
                    <div><b><i>{i*3+n+1:02d}</i>{escape(place)}</b><small>{escape(region)}</small></div>
                    <section><img src="data:image/png;base64,{before}">
                             <img src="data:image/png;base64,{after}"></section>
                    </article>''')
            page.set_content(f'''<!doctype html><meta charset=utf-8><style>{css}</style>
                <header><h1>Lone Star &nbsp; / &nbsp; Texas</h1><span>FIELD PHOTOGRAPHS &nbsp; / &nbsp; {i+1:02d}</span></header>
                <section style="justify-content:flex-start;margin-bottom:16px"><span style="width:992px">BEFORE</span><span>AFTER</span></section>
                {''.join(sections)}
                <footer>Equal camera positions, headings and fields of view
                <span>GODOT &nbsp; / &nbsp; {i+1} &nbsp; OF &nbsp; {len(sets)}</span></footer>''')
            page.evaluate('document.fonts.ready')
            page.evaluate('Promise.all(Array.from(document.images,i=>i.decode()))')
            png = target.with_name(f'{target.stem}-{i+1}.png')
            page.screenshot(path=str(png), full_page=True)
            print(png)
        browser.close()
