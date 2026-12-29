#!/usr/bin/env python3
"""Patch a Godot-generated web HTML shell only; preserves loader, URLs, and config."""
from pathlib import Path
import argparse, hashlib
p=argparse.ArgumentParser()
p.add_argument("source",type=Path)
p.add_argument("output",type=Path)
p.add_argument("--script-check",type=Path)
a=p.parse_args()
s=a.source.read_text(encoding="utf-8")
assert a.source.resolve()!=a.output.resolve(),"use a separate output"
assert 'id="canvas"' in s and 'const GODOT_CONFIG =' in s
assert s.count("</head>")==1 and s.count("</body>")==1
assert 'id="ls-fullscreen-button"' not in s
css="""<style id="ls-fullscreen-style">
#ls-fullscreen-shell {
 position: fixed; z-index: 2147483646;
 top: max(4px, env(safe-area-inset-top, 0px));
 left: 50%; transform: translateX(-50%);
 display: flex; flex-direction: column; align-items: center; gap: 5px;
 pointer-events: none; font: 600 14px/1.2 system-ui, sans-serif;
}
#ls-fullscreen-button {
 box-sizing: border-box; min-width: 44px; min-height: 44px;
 padding: 7px 10px; border: 1px solid #ffca72; border-radius: 5px;
 background: #10191bf2; color: #ffeed1; cursor: pointer;
 font: inherit; pointer-events: auto; touch-action: manipulation;
}
#ls-fullscreen-button:focus-visible { outline: 2px solid #fff; outline-offset: 2px; }
#ls-fullscreen-note {
 max-width: min(240px, calc(100vw - 100px)); padding: 8px;
 border: 1px solid #ffca72; border-radius: 5px;
 background: #10191bf5; color: #ffeed1; font-weight: 500;
}
#ls-fullscreen-note[hidden] { display: none; }
@media (max-width: 640px), (max-height: 480px) {
 #ls-fullscreen-button { padding: 5px 6px; font-size: 12px; }
}
</style>
"""
html="""<div id="ls-fullscreen-shell">
 <button id="ls-fullscreen-button" type="button" aria-label="Enter full screen" aria-pressed="false">⛶ Full screen</button>
 <span id="ls-fullscreen-note" role="status" aria-live="polite" hidden></span>
</div>
"""
js="""(function () {
 const button = document.getElementById('ls-fullscreen-button');
 const message = document.getElementById('ls-fullscreen-note');
 const canvas = document.getElementById('canvas');
 const root = document.documentElement;
 let pending = false, timer = 0;
 function say(text) {
   clearTimeout(timer);
   message.textContent = text;
   message.hidden = !text;
   if (text) timer = setTimeout(() => {
     message.hidden = true;
   }, 4500);
 }
 function update() {
   const on = Boolean(document.fullscreenElement);
   button.textContent = on ? '⛶ Exit full screen' : '⛶ Full screen';
   button.setAttribute('aria-label', on ? 'Exit full screen' : 'Enter full screen');
   button.setAttribute('aria-pressed', String(on));
 }
 function refocus() {
   if (canvas) canvas.focus({preventScroll:true});
 }
 button.addEventListener('click', async (event) => {
   event.preventDefault();
   event.stopPropagation();
   if (pending) return;
   if (typeof root.requestFullscreen !== 'function' ||
       typeof document.exitFullscreen !== 'function' ||
       document.fullscreenEnabled === false) {
     say('Full screen is unavailable in this browser.');
     return;
   }
   pending = true;
   try {
     if (document.fullscreenElement) {
       await document.exitFullscreen();
     } else {
       await root.requestFullscreen();
     }
     say('');
     update();
     refocus();
   } catch (error) {
     say('Full screen could not change. Try again or use your browser menu.');
     update();
   } finally {
     pending = false;
   }
 });
 document.addEventListener('fullscreenchange', () => { update(); refocus(); });
 document.addEventListener('fullscreenerror', () => {
   say('Full screen was blocked by the browser.');
   update();
 });
 update();
})();"""
# Mark viewport-fit=cover so safe-area CSS applies on notched displays.
s=s.replace('content="width=device-width, user-scalable=no, initial-scale=1.0"',
            'content="width=device-width, user-scalable=no, initial-scale=1.0, viewport-fit=cover"',1)
s=s.replace("</head>",css+"</head>",1)
s=s.replace("</body>",html+"<script id=\"ls-fullscreen-script\">\n"+js+"\n</script>\n</body>",1)
a.output.parent.mkdir(parents=True,exist_ok=True)
a.output.write_text(s,encoding="utf-8")
if a.script_check:
    a.script_check.write_text(js,encoding="utf-8")
print("HTML",a.output,"bytes",a.output.stat().st_size,"sha256",hashlib.sha256(a.output.read_bytes()).hexdigest())
