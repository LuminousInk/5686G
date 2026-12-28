#!/usr/bin/env python3
"""Package silent location studies from the game and plain-text Muse directions.

Run from a private directory with unaltered 96-frame camera takes. The optional
--briefs pass needs only the two tracked JSON files. No network service is used.
"""
from pathlib import Path
import argparse
import csv
import json
import os
import struct
import subprocess
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SHOTS = ROOT / 'src/ui/location_shots.json'
BRIEFS = HERE / 'location_briefs.json'
FPS = 24
SECONDS = 4
INSTRUCTIONS = (
    'One continuous silent four-second shot, 16:9, 24 fps. Use the attached game view as the layout reference for '
    'an original, highly detailed Texas wasteland. Match the lens, timing and foreground parallax. '
)
FINISH = (
    'Low warm sun, restrained tan dust, cool natural shadows, local material color and a varied sky. '
    'No yellow wash, sandstorm, cuts, artificial zoom, overlays or audio. '
    'Keep all lettering stable, all people and vehicles in place, and all architecture rigid.'
)


def run(args):
    subprocess.run([str(x) for x in args], check=True)


def records():
    shots = json.loads(SHOTS.read_text(encoding='utf-8'))
    notes = json.loads(BRIEFS.read_text(encoding='utf-8'))
    if shots.keys() != notes.keys():
        raise ValueError('Briefs and shots must have the same stop IDs')
    for i, (key, data) in enumerate(shots.items()):
        title = data['title']
        move, texture, anchor = notes[key]
        prompt = INSTRUCTIONS + ' '.join([move, texture, anchor, FINISH])
        stem = f'{i + 1:02d}-{key}'
        cue = f'{i * SECONDS // 60:02d}:{i * SECONDS % 60:02d}'
        yield dict(id=key, title=title, stem=stem, cue=cue, data=data,
                   movement=move, detail=texture, preserve=anchor, prompt=prompt)


def write_briefs(dest, rows):
    guide = [
        'LONE STAR     /     TEXAS LOCATION STUDIES',
        'Camera briefs for Muse     •     29 stops     •     24 fps',
        '',
        'The source footage was rendered in Godot. These prompts have not been run in Muse.',
        'Use one prompt with its matching clip or start frame. Where an end frame is supported, '
        'use the corresponding final PNG. Retain the driveable space, scale and light direction '
        'when comparing the result with the level. Each time below refers to the continuous reel.',
        ''
    ]
    with (dest / 'Location-Briefs.csv').open('w', newline='', encoding='utf-8-sig') as out:
        writer = csv.writer(out)
        writer.writerow(['Start', 'Stop ID', 'Location', 'File', 'Camera', 'Material detail',
                         'Keep fixed', 'Prompt for Muse', 'Vertical FOV', 'Eye X', 'Eye Y', 'Eye Z'])
        for r in rows:
            d = r['data']
            writer.writerow([r['cue'], r['id'], r['title'], r['stem'] + '/game.mp4',
                             r['movement'], r['detail'], r['preserve'], r['prompt'], d['fov'], *d['marks'][0]])
            guide.extend([r['cue'] + '     ' + r['title'], r['stem'], '', r['prompt'], '', ''])
    (dest / 'Location-Briefs.txt').write_text('\n'.join(guide), encoding='utf-8')


def clip_info(file):
    raw = subprocess.check_output([
        'ffprobe','-v','error','-show_entries',
        'stream=codec_type,codec_name,width,height,pix_fmt,avg_frame_rate,nb_frames,duration:chapter=id,start_time,end_time',
        '-of','json',str(file)])
    return json.loads(raw)


def inspect(file, count):
    info = clip_info(file)
    if any(s['codec_type']=='audio' for s in info['streams']):
        raise ValueError(f'{file} should be silent')
    video, = [s for s in info['streams'] if s['codec_type']=='video']
    measured = [video[key] for key in ('codec_name','width','height','pix_fmt','avg_frame_rate')]
    if measured != ['h264',1280,720,'yuv420p','24/1']:
        raise ValueError(f'{file} has unexpected video format {measured}')
    if int(video['nb_frames']) != count * FPS * SECONDS or abs(float(video['duration'])-count*SECONDS) > .001:
        raise ValueError(f'{file} is the wrong length')
    if count > 1:
        chapters = info.get('chapters', [])
        intervals = [(float(c['start_time']),float(c['end_time'])) for c in chapters]
        if intervals != [(i * SECONDS, (i+1) * SECONDS) for i in range(count)]:
            raise ValueError(f'Broken chapter boundaries in {file}')
    print(file.name, video['nb_frames'], 'frames', flush=True)


def bundle(src, dest, rows):
    with tempfile.TemporaryDirectory(dir=dest) as tmp:
        staging = Path(tmp)
        clips, chapters = [], [';FFMETADATA1','title=Lone Star / Texas location studies']
        archive = staging / 'Location-References.zip'
        with zipfile.ZipFile(archive,'w',zipfile.ZIP_STORED) as out:
            out.write(SHOTS, 'Cameras.json')
            for name in ['Location-Briefs.txt','Location-Briefs.csv']:
                out.write(dest / name, name)
            for i, r in enumerate(rows):
                key, stem = r['id'], r['stem']
                video = (src / 'clips' / (key + '.mp4')).resolve()
                inspect(video, 1)
                out.write(video, stem + '/game.mp4')
                out.writestr(stem + '/Muse.txt', r['prompt'] + '\n')
                for number, title in [(0,'Start'),(48,'Middle'),(95,'End')]:
                    photo = src / 'keys' / f'{key}-{number:04d}.png'
                    with photo.open('rb') as image:
                        header = image.read(24)
                        if header[:8] != b'\x89PNG\r\n\x1a\n' or struct.unpack('>II',header[16:24]) != (1280,720):
                            raise ValueError(f'Invalid keyframe {photo}')
                    out.write(photo, stem + '/' + title + '.png')
                path = str(video).replace("'", "'\\''")
                clips.append(f"file '{path}'")
                chapters.extend(['[CHAPTER]', 'TIMEBASE=1/1000', f'START={i*SECONDS*1000}',
                                 f'END={(i+1)*SECONDS*1000}', 'title=' + r['title']])
        with zipfile.ZipFile(archive) as out:
            bad = out.testzip()
            if bad:
                raise ValueError(f'Damaged archive member {bad}')
        playlist = staging / 'playlist.txt'
        playlist.write_text('\n'.join(clips)+'\n',encoding='utf-8')
        tags = staging / 'chapters.ffmeta'
        tags.write_text('\n'.join(chapters)+'\n',encoding='utf-8')
        film = staging / 'Texas-Location-Reel.mp4'
        common = ['ffmpeg','-nostdin','-hide_banner','-v','error','-xerror']
        run(common+['-f','concat','-safe','0','-i',playlist,'-f','ffmetadata','-i',tags,
                    '-map','0:v:0','-map_metadata','1','-map_chapters','1',
                    '-an','-c:v','copy','-movflags','+faststart',film])
        inspect(film,len(rows))
        run(common+['-threads','2','-i',film,'-map','0:v:0','-f','null','-'])
        os.replace(film,dest / film.name)
        os.replace(archive,dest / archive.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('work', type=Path, help='Private work directory containing clips and keys')
    parser.add_argument('output', type=Path, help='Private delivery directory')
    parser.add_argument('--briefs', action='store_true', help='Write just text and CSV documents')
    args = parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    rows = list(records())
    write_briefs(args.output,rows)
    if not args.briefs:
        bundle(args.work, args.output, rows)


if __name__ == '__main__':
    main()
