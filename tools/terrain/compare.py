"""Fix world-space camera positions, then package paired native screenshots."""
import argparse
import ast
from base64 import b64encode
import json
from pathlib import Path
from zipfile import ZipFile

import numpy as np
from PIL import Image

from film import ROOT, SETS
from relief_map import terrain


def cameras():
    source = (ROOT/'src/world/flight_path.gd').read_text()
    shots = ast.literal_eval(source.split('const SHOTS := ')[1].split('const REGIONS')[0])
    heights = np.fromfile(ROOT/'src/world/beds.bin', '<f4').reshape(2048, 1024)

    def mark(item):
        x, y, z = item
        level = float(terrain(np.array(x), np.array(z), heights))
        return [x, y+level, z]

    locations = {}
    for key, (title, count, fov, a, b, c, aim, *_) in shots.items():
        start, control, end = [np.array(mark(point)) for point in (a, b, c)]
        locations[key] = {
            'name': title, 'region': SETS[key][0], 'fov': fov, 'eye': list(start),
            'target': mark(aim), 'focus': list(.25*start+.5*control+.25*end)
        }
    locations['yard'] = {
        'name': 'Brazos Boneyard', 'region': 'Central Iron Belt', 'fov': 57.,
        'eye': [92., 116., 126.], 'target': [0., 0., 0.], 'focus': [92., 116., 126.]
    }
    return locations


def package(args):
    views = []
    metadata = json.loads(args.cameras.read_text())
    with ZipFile(args.output.with_suffix('.zip'), 'w') as archive:
        archive.write(args.cameras, 'cameras.json')
        for key, data in metadata.items():
            frame = key+'-0000.png'
            after = next((folder/frame for folder in args.after if (folder/frame).exists()), None)
            if not after:
                raise FileNotFoundError('Missing revised view '+frame)
            view = [key, data['region'], data['name']]
            for stage, path in [('before', args.before/frame), ('after', after)]:
                with Image.open(path) as picture:
                    if picture.size != (1280, 720):
                        raise ValueError('Expected 1280 by 720 for '+str(path))
                    picture.verify()
                raw = path.read_bytes()
                view.append(b64encode(raw).decode('ascii'))
                archive.writestr(key+'-'+stage+'.png', raw)
            views.append(view)
    if args.output.suffix.lower() == '.png':
        from pairs import render
        render(views, args.output, args.browser)
        return
    template = Path(__file__).with_suffix('.html').read_text()
    payload = json.dumps(views, separators=(',', ':')).replace('</', r'<\/')
    args.output.write_text(template.replace('/*VIEWS*/', payload))
    print(f'Packed {len(views)} views into {args.output} and a ZIP of the original PNGs')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    commands = cli.add_subparsers(dest='command', required=True)
    calibration = commands.add_parser('cameras')
    calibration.add_argument('output', type=Path)
    pack = commands.add_parser('pack')
    pack.add_argument('output', type=Path, help='HTML or numbered PNGs. A matching ZIP is also saved.')
    pack.add_argument('--browser', help='Path to an installed Chromium executable for PNG export')
    pack.add_argument('cameras', type=Path)
    pack.add_argument('before', type=Path)
    pack.add_argument('after', type=Path, nargs='+')
    args = cli.parse_args()
    if args.command == 'cameras':
        args.output.write_text(json.dumps(cameras(), indent=2)+'\n')
    else:
        package(args)
