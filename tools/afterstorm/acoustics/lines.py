"""Prepare spatial mono performances and 20 ms mouth tracks from approved dialogue takes."""
from pathlib import Path
import argparse
import hashlib
import json
from fractions import Fraction

import numpy as np
import soundfile as sf
from scipy import ndimage, signal

HZ = 32000
WINDOW = HZ//50
ROOT = Path(__file__).resolve().parents[3]


def lookup(person):
    path = ROOT / 'content/story/talk' / (person+'.dialogue')
    return [line.strip().split(': ',1)[1] for line in path.read_text().splitlines()
            if line.strip().lower().startswith(person+': ')]


def gate(data):
    # Work with 5 ms energies. Ignore mouth clicks in the silence before the first inhale.
    frames = len(data)//160
    return np.sqrt(np.mean(data[:160*frames].reshape(-1,160)**2,1))


def split(data, rows):
    y = gate(data)
    edges = [0]
    for left,right in zip(rows,rows[1:]):
        t = int(round((left[2]+right[1])*100))
        a,b=max(t-88,0),min(t+89,len(y))
        # Prefer a quiet 125 ms rest near the marked splice. Do not clip word endings.
        quiet = ndimage.maximum_filter1d(y,25)
        j = a+np.argmin(quiet[a:b]/max(.0001,np.max(y))+.000012*abs(np.arange(a,b)-t))
        assert quiet[j]<np.max(y)*.021,(left[0],right[0],j/200,quiet[j]/np.max(y))
        edges.append(j*160)
    edges.append(len(data))
    for i,row in enumerate(rows):
        x=data[edges[i]:edges[i+1]].copy()
        levels=gate(x)
        voiced=ndimage.median_filter(levels,5)>max(.0005,np.max(levels)*.013)
        # Reject isolated ticks in the leader. Demand 35 ms above the gate within 95 ms.
        strong=ndimage.median_filter(levels,5)>max(.001,np.max(levels)*.028)
        speech=np.flatnonzero(ndimage.uniform_filter1d(strong.astype(float),19,mode='constant')>.36)
        active=np.flatnonzero(voiced&(np.arange(len(levels))>=speech[0]-24)&(np.arange(len(levels))<=speech[-1]+24))
        start=max(0,(active[0]-13)*160)
        end=min(len(x),(active[-1]+27)*160)
        assert end>start+HZ*.18,row[0]
        yield row,(edges[i]+start)/HZ,(edges[i]+end)/HZ,x[start:end]


def grade(x):
    y=signal.sosfilt(signal.butter(2,66,fs=HZ,btype='highpass',output='sos'),x)
    # Moderate syllabic compression, retaining dynamics between a murmur and a warning.
    width=int(HZ*.115)
    env=np.sqrt(np.maximum(1e-12,ndimage.uniform_filter1d(y*y,width)))
    pivot=np.quantile(env,.8)
    gain=np.minimum(1.,(max(.001,pivot*.75)/env)**.43)
    y*=ndimage.uniform_filter1d(gain,int(HZ*.035))
    mid=gate(y)
    active=mid[mid>np.max(mid)*.07]
    y*=.11/max(1e-6,np.sqrt(np.mean(active**2)))
    peak=ndimage.maximum_filter1d(np.abs(y),641)
    y*=ndimage.uniform_filter1d(np.minimum(1.,.76/np.maximum(.001,peak)),475)
    # Fade to and from true zero on each cue for gapless skipping in the player.
    y[:384]*=np.linspace(0.,1.,384)**1.65
    y[-1184:]*=np.linspace(1.,0.,1184)**1.4
    return y


def envelope(y):
    y=np.pad(y,(0,(-len(y))%WINDOW))
    level=np.sqrt(np.mean(y.reshape(-1,WINDOW)**2,1))
    level=np.clip((level-.003)/(max(.015,np.quantile(level,.96))-.003),0.,1.)
    return np.rint(level*255).astype(np.uint8).tolist()


def build(source, names):
    dest=ROOT/'src/afterstorm/dialogue'
    dest.mkdir(parents=True,exist_ok=True)
    path=dest/'index.json'
    report=Path(__file__).parent/'dialogue-receipt.json'
    ledger=json.loads((source/'cuts.json').read_text())
    index=json.loads(path.read_text()) if names and path.exists() else {}
    receipt=json.loads(report.read_text()) if names and report.exists() else {}
    seen=set()
    for key,take in ledger.items():
        if names and key not in names:
            continue
        actor=take['person']
        lines=lookup(actor)
        x,hz=sf.read(source/(key+'.wav'),always_2d=True)
        ratio=Fraction(HZ,hz)
        x=signal.resample_poly(x.mean(1),ratio.numerator,ratio.denominator)
        print('Performance',key,flush=True)
        for row,a,b,data in split(x,take['rows']):
            i=row[0]
            if i in take['skip']:
                continue
            line=lines[i]
            assert line==row[3],(actor,i,line,row[3])
            assert (actor,i) not in seen,(actor,i)
            seen.add((actor,i))
            filename=f'{actor}_{i:03}.ogg'
            y=grade(data)
            sf.write(dest/filename,y,HZ,format='OGG',subtype='VORBIS',compression_level=.57)
            v,sample=sf.read(dest/filename)
            assert len(v)==len(y) and sample==HZ
            level=envelope(v)
            peak=float(np.max(np.abs(v)))
            assert .05<peak<.97,(filename,peak)
            assert max(level[:20])>=10 and min(level[-5:])<10,(filename,level[:20],level[-5:])
            index.setdefault(actor,{})[line]=[filename,level]
            receipt[filename]={'source':key,'in':round(a,4),'out':round(b,4),'peak_db':round(20*np.log10(peak),1),
                               'words':hashlib.sha256(line.encode()).hexdigest()[:16]}
            print(f'{i}  {a:.3f}..{b:.3f}  {line[:20]}',flush=True)
    assert sum(map(len,index.values()))==len(receipt)
    path.write_text(json.dumps(index,ensure_ascii=False,sort_keys=True,separators=(',',':'))+'\n')
    report.write_text(json.dumps(receipt,ensure_ascii=False,indent=2,sort_keys=True)+'\n')
    print('Total',len(receipt),'individually timed lines,',round(sum(x['out']-x['in'] for x in receipt.values()),1),'seconds')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('--only',nargs='+')
    cfg=parser.parse_args()
    build(cfg.source,cfg.only)
