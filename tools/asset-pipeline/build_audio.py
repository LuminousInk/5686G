#!/usr/bin/env python3
"""Cut, level and encode the sound library, then write its index and its credits.

python -I build_audio.py SOURCES REPO [id prefix ...]
SOURCES holds one folder per pack, named as in audio_recipe.json. Needs numpy and ffmpeg.
Levels: one-shots by their loudest tenth of a second, loops and music by integrated loudness.
"""
import json
from pathlib import Path
import re
import subprocess
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
DL, REPO, ONLY = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:]
BOOK = json.loads((HERE/"audio_recipe.json").read_text())
OUT = REPO/"src/archive/audio"
RATE = 44100
SHOT, LOOP, MUSIC, CEILING = -16.0, -23.0, -20.0, -1.0


def db(value: float) -> float:
    return float(20*np.log10(max(value,1e-9)))


def find(slug: str, tail: str) -> Path:
    hits = [p for p in sorted((DL/slug).rglob("*")) if p.is_file() and "__MACOSX" not in p.parts and str(p).endswith("/"+tail)]
    if not hits:
        raise SystemExit(f"missing {slug}:{tail}")
    return hits[0]


def load(path: Path, channels: int) -> np.ndarray:
    raw = subprocess.run(["ffmpeg","-v","error","-i",path,"-ac",str(channels),"-ar",str(RATE),"-f","f32le","-"],
                         capture_output=True,check=True).stdout
    return np.frombuffer(raw,np.float32).reshape(-1,channels).astype(np.float64)


def heard(x: np.ndarray) -> np.ndarray:
    """The ear's weighting, roughly: little below 100 Hz, a lift above 2 kHz."""
    f = np.fft.rfftfreq(len(x),1/RATE)[:,None]
    weight = f**2/(f**2+80**2)*(1+.58*f**2/(f**2+1700**2))
    return np.fft.irfft(np.fft.rfft(x,axis=0)*weight,len(x),axis=0)


def loudest(x: np.ndarray) -> float:
    y = (heard(x)**2).mean(1)
    n = min(len(y),RATE//10)
    total = np.cumsum(np.r_[0,y])
    return float(10*np.log10(max((total[n:]-total[:-n]).max()/n,1e-12)))


def integrated(x: np.ndarray) -> float:
    run = subprocess.run(["ffmpeg","-hide_banner","-nostats","-f","f32le","-ar",str(RATE),"-ac",str(x.shape[1]),"-i","-",
                          "-af","ebur128","-f","null","-"],input=x.astype(np.float32).tobytes(),capture_output=True)
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS",run.stderr.decode())[-1])


def trim(x: np.ndarray) -> np.ndarray:
    level = abs(x).max(1)
    live = np.flatnonzero(level>level.max()*.004)
    return x[max(0,live[0]-60):live[-1]+400]


def limit(x: np.ndarray, top: float) -> np.ndarray:
    """Turn the loudest moments down smoothly instead of clipping them."""
    need = np.minimum(1,top/np.maximum(abs(x).max(1),1e-9))
    hold = 220
    padded = np.pad(need,hold,constant_values=1)
    low = np.lib.stride_tricks.sliding_window_view(padded,2*hold+1).min(1)
    smooth = np.convolve(np.pad(low,hold,mode="edge"),np.ones(2*hold+1)/(2*hold+1),"valid")
    return x*np.minimum(smooth,need)[:,None]


def cut(source: str, item: dict) -> np.ndarray:
    slug,_,rest = source.partition(":")
    tail,_,span = rest.partition("@")
    x = load(find(slug,tail),item.get("channels",1))
    if span:
        start,length = [float(v) for v in span.split("+")]
        x = x[int(start*RATE):int((start+length)*RATE)]
    if item.get("channels",1)==1:  # rumble below hearing only eats headroom; far-off versions lose their highs to the air
        f = np.fft.rfftfreq(len(x),1/RATE)[:,None]
        keep = f**4/(f**4+35**4)/(1+(f/item.get("low",1e9))**2)
        x = np.fft.irfft(np.fft.rfft(x,axis=0)*keep,len(x),axis=0)
    if item.get("loop"):
        seam = int(item.get("seam",0)*RATE)
        if seam:
            rise = np.sqrt(np.linspace(0,1,seam))[:,None]
            x[:seam] = x[:seam]*rise+x[-seam:]*rise[::-1]
            x = x[:-seam]
        return x-x.mean(0)
    x = trim(x)
    fade = min(len(x)//3,int(RATE*item.get("fade",.25 if span else .012)))
    x[-fade:] *= np.linspace(1,0,fade)[:,None]**1.5
    lead = min(len(x)//8,int(RATE*(.02 if span and item.get("soft") else .001)))
    x[:lead] *= np.linspace(0,1,lead)[:,None]
    return x


def level(x: np.ndarray, item: dict, target: float) -> np.ndarray:
    whole = target!=SHOT
    gain = target-(integrated(x) if whole else loudest(x))
    # The limiter may shave six decibels off a crack; past that the sound simply stays quieter.
    gain = min(gain,CEILING+6-db(abs(x).max()))
    return limit(x*10**(gain/20),10**(CEILING/20))


def write(x: np.ndarray, path: Path, quality: str) -> dict:
    path.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(["ffmpeg","-y","-v","error","-f","f32le","-ar",str(RATE),"-ac",str(x.shape[1]),"-i","-","-map_metadata","-1",
                    "-c:a","libvorbis","-q:a",quality,path],input=x.astype(np.float32).tobytes(),check=True)
    y = load(path,x.shape[1])
    spectrum = abs(np.fft.rfft(y.mean(1)*np.hanning(len(y))))**2
    centre = (spectrum*np.fft.rfftfreq(len(y),1/RATE)).sum()/max(spectrum.sum(),1e-12)
    return {"file":str(path.relative_to(OUT)),"seconds":round(len(y)/RATE,2),"peak":round(db(abs(y).max()),1),
            "loudest":round(loudest(y),1),"centre_hz":round(float(centre)),"kb":path.stat().st_size//1024}


def credit(slugs) -> str:
    return "; ".join(f'{BOOK["packs"][s]["title"]} by {BOOK["packs"][s]["author"]} ({BOOK["packs"][s]["licence"]})' for s in dict.fromkeys(slugs))


def main() -> None:
    library = {"sounds":{},"music":{}}
    report,used = [],{}
    for kind,target in (("sounds",SHOT),("music",MUSIC)):
        for name,item in BOOK[kind].items():
            files,slugs = [],[]
            for i,source in enumerate(item["from"]):
                slug = source.split(":")[0]
                if BOOK["packs"][slug].get("each"):
                    slug = source.split("@")[0]
                slugs.append(slug)
                used.setdefault(slug,[]).append(name)
                folder = "music" if kind=="music" else "sfx"
                path = OUT/folder/(name.replace(".","_")+(f"_{i+1}" if len(item["from"])>1 else "")+".ogg")
                files.append("res://archive/audio/"+str(path.relative_to(OUT)))
                if not ONLY or any(name.startswith(p) for p in ONLY):
                    goal = LOOP if item.get("loop") and kind=="sounds" else target
                    x = level(cut(source,item),item,goal)
                    row = write(x,path,item.get("quality","2" if kind=="music" else "3"))
                    report.append(row)
                    print(name,row,flush=True)
            entry = {"gain":item["gain"],"credit":credit(slugs)}
            if kind=="sounds":
                entry |= {"files":files,"bus":item.get("bus","SFX")}
                entry |= {k:item[k] for k in ("reach","spread") if k in item}
            else:
                entry["file"] = files[0]
            if item.get("loop"):
                entry["loop"] = True
            library[kind][name] = entry
    (REPO/"content/audio/library.json").write_text(json.dumps(library,indent="\t",ensure_ascii=False)+"\n")
    lines = list(BOOK["people"])
    for slug in sorted(used,key=lambda s: BOOK["packs"][s]["title"].lower()):
        p = BOOK["packs"][slug]
        lines.append(f'{p["title"]} by {p["author"]}, {p["licence"]}, {p["url"]}. Changes: {p.get("changes","cut, levelled and re-encoded")}.')
    folder = REPO/"content/credits"
    folder.mkdir(parents=True,exist_ok=True)
    (folder/"people_audio.json").write_text(json.dumps({"lines":lines},indent="\t",ensure_ascii=False)+"\n")
    text = ["# Sound and music credits","","Everything here is finished work by other people, cut and levelled for the game. The files themselves are not in this repository.",
            "Written by `tools/asset-pipeline/build_audio.py` from `audio_recipe.json`.","","| Work | Author | Licence | Source | Used for |","|---|---|---|---|---|"]
    for slug in sorted(used,key=lambda s: BOOK["packs"][s]["title"].lower()):
        p = BOOK["packs"][slug]
        text.append(f'| {p["title"]} | {p["author"]} | {p["licence"]} | {p["url"]} | {", ".join(dict.fromkeys(used[slug]))} |')
    (REPO/"content/audio/CREDITS-AUDIO.md").write_text("\n".join(text)+"\n")
    if not ONLY:
        (DL.parent/"audio_report.json").write_text(json.dumps(report,indent=1))
    print(len(report),"files",sum(r["kb"] for r in report)//1024,"MB")


main()
