"""Assemble the PNGs from flythrough.gd. Requires FFmpeg with libass and NumPy.

python tools/terrain/film.py tour.mp4 /tmp/tour
python tools/terrain/film.py streets.mp4 /tmp/downtown --cities
python tools/terrain/film.py rangers.mp4 /tmp/holdings --rangers
python tools/terrain/film.py close-ups.mp4 /tmp/reel --model-tour
"""
import argparse
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
FPS = 24
RATE = 24000
SETS = {
    'road': ('Central Iron Belt','I-35 North',None),
    'ridge': ('Crimson Hollow','Canyon Dam',None),
    'river': ('Crimson Hollow','Guadalupe River','river_walk'),
    'scorch': ('Brazos Scorch','Poseidon Refinery','locomotive.no6.steam_hiss'),
    'capitol': ('Balcones Blacktop','New Austin','capitol'),
    'fault': ('Chalk Basin','Comanche Peak',None),
    'span': ('Chalk Basin','Paluxy Canyon',None),
    'metro': ('Glowing Metroplex','Dallas','dealey'),
}
STREETS = {
    'mission': ('San Antone', 'Mission Road', 'river_walk'),
    'goods': ('New Austin', 'Dry Goods', 'capitol'),
    'lookout': ('New Austin', 'East Watch', 'capitol'),
    'grain': ('Waco', 'Brazos Co-op', None),
    'lift': ('Paluxy Canyon', 'Quarry Road', None),
    'packing': ('Fort Worth', 'Packing Company', None),
    'hotel': ('Dallas', 'Old Hotel', 'dealey'),
    'dealey': ('Glowing Metroplex', 'Dealey Crater', 'dealey'),
}
RANGERS = {
    'brushy': ('Ranger farms', 'Brushy Wells', None),
    'elgin': ('Grain exchange', 'Elgin Switch', None),
    'radio': ('Ranger dispatch', 'Congress Radio', 'capitol'),
    'tower': ('Supply post', 'UT Tower', 'capitol'),
    'pike': ('Texas Capitol', 'Ranger Headquarters', 'capitol'),
    'terraces': ('Ranger farms', 'Bee Cave Terraces', None),
    'clinic': ('Caravan clinic', 'Buda Crossing', None),
    'maize': ('Ranger farms', 'Creedmoor Fields', None),
}
TITLES = """[Script Info]
ScriptType: v4.00+
PlayResX: 1280
PlayResY: 720
ScaledBorderAndShadow: yes
WrapStyle: 2
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Region,Nunito Black,18,&H008ED5FF,&H008ED5FF,&H90251C13,&H881E1C17,0,0,0,0,100,100,2,0,1,0.75,1.2,7,0,0,0,1
Style: Place,Nunito Black,37,&H00EEFAFF,&H00EEFAFF,&H88251C13,&H88241F18,0,0,0,0,100,100,0.3,0,1,1,1.7,7,0,0,0,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""


def timestamp(seconds):
    return '0:%02d:%05.2f'%(seconds//60,seconds%60)


def caption(index,view,start,duration):
    region,title,_ = view
    prefix = 'Dialogue: 0,'+timestamp(start+.08)+','+timestamp(start+min(duration-.26,2.99))+','
    effect = r'{\pos(53,%d)\fad(220,390)\blur0.6}'
    return (prefix+'Region,,0,0,0,,'+effect%606+f'{index:02d}   /   {region.upper()}\n'
            +prefix+'Place,,0,0,0,,'+effect%630+title+'\n')


def source(name):
    with wave.open(str(ROOT/'src/beta/sound'/(name+'.wav')),'rb') as stream:
        if (stream.getframerate(),stream.getsampwidth(),stream.getnchannels())!=(RATE,2,1):
            raise ValueError('Unexpected sample format in '+name)
        return np.frombuffer(stream.readframes(stream.getnframes()),'<i2').astype(float)/32768.


def sound(path,frames,cuts):
    # The game's existing ambient effects only. Keep the wind uninterrupted
    # between cuts and let the local Foley bleed through the transitions.
    count = frames*RATE//FPS
    wind = np.resize(source('wind'),count+RATE*2)
    mix = np.column_stack((wind[:count],wind[RATE:RATE+count]))
    mix += .56*mix[:,::-1].copy()
    for name,start,duration in cuts:
        if not name:
            continue
        audio = source(name)
        t0 = max(0,round((start-.16)*RATE))
        n = min(len(audio),round((duration+.64)*RATE),count-t0)
        fade = np.minimum(1,np.minimum(np.arange(n),np.arange(n)[::-1])/(RATE*.53))
        mix[t0:t0+n] += .28*(fade*audio[:n])[:,None]
    fade = np.interp(np.arange(count)/RATE,[0,.4,count/RATE-.85,count/RATE],[0,1,1,0])
    mix *= fade[:,None]*min(.071/np.sqrt(np.mean(mix**2)),.79/np.max(abs(mix)))
    with wave.open(str(path),'wb') as stream:
        stream.setparams((2,2,RATE,count,'NONE','not compressed'))
        stream.writeframes(np.rint(mix*32767).astype('<i2').tobytes())


def collection():
    script = (ROOT/'src/ui/survey_flight.gd').read_text()
    count = int(re.search(r'const PASS_FRAMES := (\d+)',script)[1])
    names = re.findall(r'^\s*\["([^"]+?)  /  ([^"]+)"',script,re.M)
    if not names:
        raise ValueError('No close-up cameras found')
    views = {f'spot{i:02d}': (area,title,None)
             for i,(area,title) in enumerate(names,1)}
    return views,dict.fromkeys(views,count)


def build(args,work):
    shots = (ROOT/'src/world/flight_path.gd').read_text()
    numbers = dict(re.findall(r'^\s*"([a-z]+)": \["[^"]+",(\d+),',shots,re.M))
    if args.model_tour:
        views,numbers = collection()
    else:
        views = STREETS if args.cities else RANGERS if args.rangers else SETS
    frames,captions,cuts = 0,TITLES,[]
    chapters = [";FFMETADATA1"]
    for i,key in enumerate(args.shots or views,1):
        if key not in views:
            raise ValueError('Unknown shot for this tour: '+key)
        n = int(numbers[key])
        captures = [p for p in args.folders if (p/(key+'-0000.png')).is_file()]
        if len(captures)!=1:
            raise ValueError('Provide one capture folder for '+key)
        captions += caption(i,views[key],frames/FPS,n/FPS)
        cuts.append((views[key][2],frames/FPS,n/FPS))
        chapters.extend(('[CHAPTER]',f'TIMEBASE=1/{FPS}',f'START={frames}',
                         f'END={frames+n}',f'title={views[key][1]}'))
        for f in range(n):
            image = captures[0]/f'{key}-{f:04d}.png'
            if not image.is_file():
                raise FileNotFoundError(image)
            (work/f'{frames:04d}.png').symlink_to(image.resolve())
            frames += 1
    sound(work/'location.wav',frames,cuts)
    (work/'labels.ass').write_text(captions)
    (work/'places.txt').write_text('\n'.join(chapters)+'\n')
    print('Encoding',frames,'frames,',round(frames/FPS,2),'seconds')
    video_filter = 'scale=out_color_matrix=bt709'
    if not args.clean:
        fonts = ROOT/'src/addons/phantom_camera/fonts'
        video_filter = f'ass=labels.ass:fontsdir={fonts},'+video_filter
    title = ('Model tour' if args.model_tour else 'City streets' if args.cities else
             'Ranger territory' if args.rangers else 'Texas corridor')
    subprocess.run([
        'ffmpeg','-nostdin','-y','-v','error','-framerate',str(FPS),'-i','%04d.png',
        '-i','location.wav','-f','ffmetadata','-i','places.txt',
        '-map','0:v:0','-map','1:a:0','-map_chapters','2','-vf',video_filter,'-c:v','libx264','-crf','16','-threads','3',
        '-pix_fmt','yuv420p','-colorspace','bt709','-color_trc','bt709','-color_primaries','bt709',
        '-c:a','aac','-ar','48000','-b:a','160k','-movflags','+faststart',
        '-metadata','title=Lone Star | '+title,str(args.output.resolve())],cwd=work,check=True)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    parser.add_argument('folders',type=Path,nargs='+')
    parser.add_argument('--clean',action='store_true',help='Omit location captions')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--cities',action='store_true',help='Use the cities itinerary')
    mode.add_argument('--rangers',action='store_true',help='Use Ranger territory')
    mode.add_argument('--model-tour',action='store_true',help='Use the local model close-ups')
    parser.add_argument('--shots',nargs='+',help='Order the chosen locations by shot ID')
    with TemporaryDirectory() as tmp:
        build(parser.parse_args(),Path(tmp))
