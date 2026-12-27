"""Export the atlas directly to PNG, with no controls or browser requirement for the reader."""
from argparse import ArgumentParser
from pathlib import Path
from tempfile import TemporaryDirectory

from playwright.sync_api import sync_playwright

from package import build


PRINT = """
aside, section, #hint, #track {display:none !important}
header b{font-size:13px;letter-spacing:3px}
header p{margin:5px 0;color:#eee4d2;font:16px system-ui}
#tags button{font-size:15px;font-weight:650;text-shadow:0 1px 1px #000,0 0 5px #000,0 0 8px #000}
#compass{top:5%;right:4%;bottom:auto;width:67px;height:67px}
#compass svg{width:52px;height:52px}
footer{font:15px system-ui;border-top:1px solid #beaf9560;padding-top:18px;bottom:4.5%}
footer p{margin:0}#legend{gap:29px}#legend i{width:31px}
"""


def render(source,out,executable,actual=False):
    with sync_playwright() as engine:
        browser = engine.chromium.launch(executable_path=executable,
            args=['--enable-unsafe-swiftshader','--ignore-gpu-blocklist',
                  '--use-gl=angle','--use-angle=swiftshader'])
        page = browser.new_page(viewport={'width':1580,'height':830},
                                device_scale_factor=2,offline=True,reduced_motion='reduce')
        page.set_default_timeout(180000)
        page.on('pageerror',lambda error: print(str(error)[:250]))
        page.set_content(source,wait_until='domcontentloaded')
        page.wait_for_selector('#status',state='detached')
        if actual:
            page.click('#height')
        page.add_style_tag(content=PRINT)
        page.locator('header b').evaluate("el=>el.textContent='★   LONE STAR   /   TEXAS'")
        scale = 'True game height' if actual else 'Vertical scale  2.5×'
        page.locator('footer p').evaluate("(el,word)=>el.textContent=word",
             '20 m contours    ·    '+scale+'    ·    Heights relative to Brazos Boneyard')
        page.wait_for_function("() => document.fonts.status==='loaded'")
        page.screenshot(path=str(out),timeout=180000)
        print(out,page.locator('#tags button:visible').count(),'visible map labels')
        browser.close()


if __name__=='__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('survey',type=Path)
    cli.add_argument('output',type=Path)
    cli.add_argument('--browser',help='Path to an installed Chromium executable')
    cli.add_argument('--true-height',action='store_true')
    args = cli.parse_args()
    with TemporaryDirectory() as tmp:
        page = Path(tmp)/'source.html'
        build(args.survey,page)
        render(page.read_text(),args.output,args.browser,args.true_height)
