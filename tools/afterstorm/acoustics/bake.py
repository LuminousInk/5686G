#!/usr/bin/env python3
"""Render the desktop sound-effect palette from local source packs. See README.md."""
from collections import defaultdict
from fractions import Fraction
from pathlib import Path
import argparse
import json
import numpy as np
import soundfile as sf
from scipy import signal, ndimage
from palette import ALIASES, PACKS, SOUND, library

HZ = 44100
LICENSES = {
    'CC0 1.0': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'CC-BY 3.0': 'https://creativecommons.org/licenses/by/3.0/',
    'CC-BY 4.0': 'https://creativecommons.org/licenses/by/4.0/',
}
EXTRA = 'Lone Star weather, ambience, alarms, impacts and exertion, generated with OpenAI Sound'


def find(source, slug, track):
    folder = source / ('generated' if slug == SOUND else f'sources/{slug}')
    track = ALIASES.get(track,track)
    matches = sorted(f for f in folder.rglob(track) if f.as_posix().endswith('/'+track))
    if len(matches)!=1:
        raise FileNotFoundError(f'{slug}/{track} resolved to {matches}')
    return matches[0]


def weight(x, frequency, typ='highpass'):
    filt = signal.butter(2,frequency,fs=HZ,btype=typ,output='sos')
    return signal.sosfilt(filt,x,axis=0)


def cut(asset, span, entry):
    channels = entry.get('channels',1)
    with sf.SoundFile(asset) as sound:
        duration = float(sound.frames)/sound.samplerate
        rate = sound.samplerate
        if span:
            start, duration = [float(i) for i in span.split('+')]
            sound.seek(int(start*rate))
        data = sound.read(round(duration*rate),always_2d=True)
    if channels == 1:
        data = data.mean(1,keepdims=True)
    elif data.shape[1] == 1:
        data = np.repeat(data,2,axis=1)
    if rate!=HZ:
        ratio = Fraction(HZ,rate)
        data = signal.resample_poly(data,ratio.numerator,ratio.denominator,axis=0)
    assert len(data)>HZ//100 and np.max(abs(data))>1e-6, asset
    if 'thunder_ambience' in asset.name:
        # Start just before the first crack. Travel time belongs to the world simulation.
        envelope = ndimage.uniform_filter1d(data[:,0]**2,HZ//100)
        onset = np.flatnonzero(envelope>envelope.max()*.05)[0]
        data = data[max(0,onset-round(.043*HZ)):]
    if not entry.get('loop'):
        # Leave a short attack guard. Keep every natural rest in the storm and breath recordings.
        threshold = .006 if not (entry.get('soft') or span and 'exertion' in asset.name) else .0005
        peak = np.max(abs(data),axis=1)
        idx = np.flatnonzero(peak>peak.max()*threshold)
        data = data[max(0,idx[0]-100):idx[-1]+400]
        duration = 0.035 if entry.get('soft') else .0017
        attack = min(len(data)//10,int(duration*HZ))
        release = min(len(data)//3,int(entry.get('fade',.19 if span else .019)*HZ))
        data[:attack] *= np.linspace(0,1,attack)[:,None]
        data[-release:] *= np.linspace(1,0,release)[:,None]**1.4
    data = weight(data,entry.get('highpass',32))
    if 'low' in entry:
        data = weight(data,entry['low'],'lowpass')
    if entry.get('loop'):
        # A circular equal-power splice. The final sample runs into its original neighbour.
        n = min(len(data)//5,round(HZ*entry.get('seam',.034)))
        phase = np.linspace(0,np.pi/2,n)[:,None]
        data[:n] = data[:n]*np.sin(phase)+data[-n:]*np.cos(phase)
        data = data[:-n]
    return data


def power(data, whole=False):
    # Broadband perceived level, integrated on beds and gated to the strongest 100 ms on events.
    y = weight(data,85)
    y += .48*weight(data,1900)
    window = min(HZ//10,len(y))
    energy = (y*y).mean(1)
    return np.sqrt(energy.mean() if whole else ndimage.uniform_filter1d(energy,window,mode='constant').max())


def design(x, name, index):
    # A capacitor vent, an air impulse and a short mechanical return under the existing energy effect.
    if name=='bell.big':
        # The large iron dome reinforces the clapper transient one octave down.
        ring = signal.resample_poly(x,2,1,axis=0)
        body = weight(ring[:len(x)],2900,'lowpass')
        return x*.48 + body*.64
    if name not in ('shot.laser', 'shot.laser_small', 'shot.heavy', 'shot.shotgun'):
        return x
    rng = np.random.default_rng(4861+index)
    big = name in ('shot.heavy','shot.shotgun')
    pulse = .78 if name=='shot.laser_small' else 1.22 if big else 1.
    t = np.arange(int(HZ*.69))/HZ
    x = x/max(power(x),1e-6)
    x = np.pad(x[:,0],(0,max(len(t)-len(x),0)))
    x *= .92 if big else .49
    shock = np.sin(2*np.pi*(76*t+.97*(1-np.exp(-145*t)))/pulse)*np.exp(-t*16/pulse)
    air = weight(rng.normal(size=len(t)),90)
    crack = weight(air,7200,'lowpass')*np.exp(-t*70)
    thump = weight(air,800,'lowpass')*np.exp(-t*14)
    u = np.maximum(t-.075,0)
    detent = np.sin(2*np.pi*(1630+index*35)*u)*np.exp(-u*85)
    layer = (.62*shock+1.4*thump+1.12*crack+.15*detent)*(1-np.exp(-t*5600))
    x[:len(t)] += (1.4 if big else 3.7)*layer
    return x[:,None]


def master(x, entry, name):
    loop = entry.get('loop',False)
    level = -22 if loop else -17
    if name.startswith('shot.'):
        level = -13
    elif name.startswith('thunder'):
        level = -14
    target = 10**(level/20)
    x *= target/max(1e-6,power(x,loop))
    # Smooth gain over the exact lookahead neighbourhood so the attack survives without hard clipping.
    peaks = np.max(abs(x),axis=1)
    mode = 'wrap' if loop else 'nearest'
    curve = np.minimum(1,.77/np.maximum(1e-6,ndimage.maximum_filter1d(peaks,441,mode=mode)))
    x *= ndimage.uniform_filter1d(curve,343,mode=mode)[:,None]
    return x


def metadata(source, used):
    credits = ['Lone Star desktop effects','','Effects edited for length, mix, filtering, spatial playback and loops.',
               'The energy effects also include newly synthesized impacts and latches.',
               'Licenses below apply to their respective sounds. No endorsement is implied.','']
    manifest = {}
    for slug in sorted(used):
        if slug == SOUND:
            credits.extend([EXTRA,'Used for '+', '.join(sorted(used[slug])),''])
            continue
        pack = PACKS[slug]
        url = LICENSES[pack['licence']]
        live = json.loads((source/'sources'/f'{slug}.json').read_text())
        assert url in [u.replace('http:','https:') for u in live['licenses']],(url,slug)
        manifest[slug] = {k:live[k] for k in ('url','licence','files')}
        credits.extend([pack['title']+' by '+pack['author'], pack['url'],pack['licence']+'  '+url,
                        'Used for '+', '.join(sorted(used[slug])),''])
    for kind in ('boots','gravel','metal','water','wood'):
        txt = (source/'sources/footsteps/footsteps'/kind/'license.txt').read_text().strip()
        credits.extend(['Footsteps on '+kind,txt,''])
    return '\n'.join(credits),manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('out',type=Path)
    parser.add_argument('--receipt',type=Path)
    parser.add_argument('--only',nargs='+',help='Rebake matching prefixes of an existing complete set')
    args = parser.parse_args()
    dest = args.out
    dest.mkdir(parents=True,exist_ok=True)
    book, cuts, used = {},{},defaultdict(set)
    frames = 0
    if args.only:
        if not args.receipt or not args.receipt.exists():
            parser.error('Partial rebuild requires an existing --receipt')
        cuts = json.loads(args.receipt.read_text())['cuts']
    for name, entry in library().items():
        assets, people = [],[]
        for i, source in enumerate(entry['from']):
            slug, locator = source.split(':')
            tail, _, span = locator.partition('@')
            file = f"{name.replace('.','_')}_{i+1}.ogg"
            if not args.only or any(name.startswith(key) for key in args.only):
                asset = find(args.source,slug,tail)
                x = master(design(cut(asset,span,entry),name,i),entry,name)
                sf.write(dest/file,x,HZ,format='OGG',subtype='VORBIS',compression_level=.58)
                y,_ = sf.read(dest/file,always_2d=True)
                peak = np.max(abs(y))
                assert np.isfinite(peak) and peak>1e-5 and len(y)==len(x),file
                cuts[file] = {'recording':source, 'frames':len(y), 'peak_db':round(float(20*np.log10(peak)),1)}
            assert (dest/file).is_file() and cuts[file]['recording']==source, file
            frames += cuts[file]['frames']
            assets.append('res://afterstorm/audio/'+file)
            used[slug].add(name)
            if slug == SOUND:
                credit = EXTRA
            else:
                p = PACKS[slug]
                credit = f"{p['title']} by {p['author']} ({p['licence']})"
            if credit not in people:
                people.append(credit)
        out = {key:entry[key] for key in ('gain','reach','spread','loop') if key in entry}
        book[name] = {**out, 'credit':' / '.join(people), 'files':assets, 'bus':entry.get('bus','SFX')}
        print(name,len(assets),flush=True)
    credits, packs = metadata(args.source,used)
    (dest/'effects.json').write_text(json.dumps(book,indent=2,ensure_ascii=False)+'\n')
    (dest/'CREDITS.txt').write_text(credits+'\n')
    if args.receipt:
        args.receipt.write_text(json.dumps({'sources':packs,'cuts':cuts},indent=2,ensure_ascii=False)+'\n')
    print(len(book),'cues', len(cuts),'takes',round(frames/HZ,1),'seconds',max(a['peak_db'] for a in cuts.values()),'dB peak')


if __name__=='__main__':
    main()
