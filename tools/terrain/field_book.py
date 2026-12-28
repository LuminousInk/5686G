"""Lay out a private, offline photo guide from a native field recording.

python tools/terrain/field_book.py /tmp/field /tmp/private/In-World.png \
    --browser /usr/bin/chromium --credits /tmp/private/Model-Credits.txt
"""
import argparse
from html import escape
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import zipfile

from playwright.sync_api import sync_playwright

from route_card import ROOT, inline

GROUPS = (
    'Field equipment', 'Armory displays', 'Suits and figures',
    'Creatures and robots', 'Machines and vehicles', 'Along the highway',
    'Workshops and buildings', 'Tools and provisions', 'Salvage and medicine',
)
STYLE = """
@font-face{font-family:Map;src:url(FONT)}
*{box-sizing:border-box;margin:0}
body{background:#11201d;color:#f6ecd6;font:24px Map;padding:55px 62px 46px}
header,.label,footer{display:flex;align-items:baseline;justify-content:space-between}
.label{color:#ffc374;border-top:4px solid #f5ba6b;padding-top:21px;letter-spacing:4px}
.label span,footer,small{color:#a9c7b6}
header{margin:24px 0 31px;padding-bottom:30px;border-bottom:2px solid #536257}
h1{font:normal 95px/1 Georgia,'Liberation Serif',serif;letter-spacing:-1.5px}
p{font:normal 33px Georgia,'Liberation Serif',serif;color:#c6d4bb;margin-top:17px}
header b{font-size:68px;color:#fbba6c;letter-spacing:3px}
main{display:grid;grid-template-columns:repeat(9,minmax(0,1fr));gap:22px 18px}
article{min-width:0;background:#1e322d;border-bottom:2px solid #52685c;position:relative}
img{display:block;width:100%;height:auto;aspect-ratio:16/9}
i{position:absolute;left:0;top:0;background:#111f1cf2;color:#ffc578;
  font:24px Map;padding:5px 14px 6px;letter-spacing:.8px}
h2,small{display:block;margin:0 15px;white-space:nowrap}
h2{font-size:23px;margin-top:11px}
small{font-size:20px;margin-top:2px;margin-bottom:14px}
footer{font-size:23px;margin-top:30px;padding:22px 0 0;border-top:1px solid #52685c}
footer span{letter-spacing:3px;color:#fbc372}
.plate main{grid-template-columns:repeat(3,minmax(0,1fr));gap:25px}
.plate h1{font-size:77px}
.plate p{font-size:30px}
.plate h2{font-size:32px;margin:15px 20px 3px}
.plate small{font-size:25px;margin:0 20px 19px}
.plate i{font-size:32px;padding:6px 18px}
"""


def read_frames(folder):
    data = json.loads((folder/'field.json').read_text())
    views = []
    for n in range(1,82):
        key = f'field{n:02d}'
        path = folder/(key+'.png')
        if key not in data or not path.is_file():
            raise ValueError(f'Record model {n} before assembling its guide')
        record = data[key]
        views.append((n,record['title'],record['location'],path))
    return views


def sheet(page, views, title, target, font):
    single = len(views)<=9
    page.set_viewport_size({'width': 2656 if single else 4096,'height': 1300})
    cards = ''.join(
        f'<article><img><i>#{n:02d}</i><h2>{escape(label)}</h2><small>{escape(place)}</small></article>'
        for n,label,place,_ in views)
    page.set_content(f"""<!doctype html><meta charset="utf-8">
        <style>{STYLE.replace('FONT',font)}</style>
        <body class="{'plate' if single else 'overview'}">
        <div class="label">LONE STAR &nbsp; / &nbsp; TEXAS<span>FIELD PHOTOGRAPHS</span></div>
        <header><div><h1>{escape(title)}</h1>
        <p>Open Local Models › Find a model and enter a number such as #81.</p></div>
        <b>{views[0][0]:02d} – {views[-1][0]:02d}</b></header>
        <main>{cards}</main><footer>G advances &nbsp; / &nbsp; Shift+G goes back &nbsp; / &nbsp;
        B opens the list over the scene<span>GODOT &nbsp; / &nbsp; IN THE FIELD</span></footer>""")
    # Send each native PNG separately. Even a high-resolution capture session
    # stays well under the browser's limit on individual transport messages.
    for i,(_,_,_,path) in enumerate(views):
        page.evaluate('''async ([i, photo])=>{
            const image = document.images[i]
            image.src = photo
            await image.decode()
        }''',[i,inline(path)])
    page.evaluate('document.fonts.ready')
    overflow = page.locator('h2,small').evaluate_all(
        'nodes=>nodes.filter(n=>n.scrollWidth>n.clientWidth).map(n=>n.innerText)')
    if overflow:
        raise ValueError(f'Labels wider than the column {overflow}')
    page.screenshot(path=str(target),full_page=True,timeout=120000)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('frames',type=Path)
    parser.add_argument('output',type=Path)
    parser.add_argument('--browser')
    parser.add_argument('--credits',type=Path)
    args = parser.parse_args()
    if args.output.suffix.lower()!='.png' or args.output.resolve().is_relative_to(ROOT):
        parser.error('Save the private PNG and archive outside the repository')
    args.output.parent.mkdir(parents=True,exist_ok=True)
    font = inline(ROOT/'src/addons/phantom_camera/fonts/Nunito-Black.ttf','font/ttf')
    frames = read_frames(args.frames)
    with TemporaryDirectory() as tmp:
        plates = Path(tmp)
        with sync_playwright() as driver:
            browser = driver.chromium.launch(executable_path=args.browser)
            page = browser.new_page(offline=True)
            sheet(page,frames,'The downloaded collection',args.output,font)
            for i,title in enumerate(GROUPS):
                sheet(page,frames[i*9:i*9+9],title,plates/f'{i+1:02d}.png',font)
            browser.close()
        target = args.output.with_suffix('.zip')
        with zipfile.ZipFile(target,'w',compression=zipfile.ZIP_STORED) as archive:
            for png in sorted(plates.glob('*.png')):
                archive.write(png,'Contact sheets/'+png.name)
            for _,_,_,path in frames:
                archive.write(path,'Screenshots/'+path.name)
            archive.write(args.frames/'field.json','World positions.json')
            archive.writestr('Index.txt',''.join(
                f'field{n:02d}.png   {label}   /   {place}\n' for n,label,place,_ in frames))
            if args.credits:
                archive.write(args.credits,'Model-Credits.txt')
        with zipfile.ZipFile(target) as archive:
            if archive.testzip() is not None or len(archive.namelist())!=92+bool(args.credits):
                raise ValueError('The photo archive did not pass its integrity check')
        print(args.output,target)


if __name__=='__main__':
    main()
