"""Pack the optional offline 3D atlas. Run npm ci in this directory first."""
import argparse
import ast
from base64 import b64encode
from io import BytesIO
import json
from pathlib import Path
import subprocess
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent))
from relief_map import relief, terrain


def elevations(field=None):
    # One vertex per 16 game metres. Heights are signed decimetres.
    z, x = np.mgrid[-6830:7759:913j, -3460:1540:314j].astype('f')
    heights = np.rint(terrain(x, z, field) * 10).astype('<i2')
    return b64encode(heights.tobytes()).decode()


def survey_data(work):
    sites = json.loads((ROOT/'content/zones/sector_index.json').read_text())['sectors']
    lines = json.loads((work/'roads.json').read_text())
    roads = []
    for name, route in lines['roads'].items():
        knots = [list(np.round(point, 1)) for point in route[::5]+[route[-1]]]
        roads.append([name, knots])
    return {
        'elev': elevations(),
        'map': b64encode((ROOT/'src/world/corridor_relief.png').read_bytes()).decode(),
        'places': [[p['title'].split(' · ')[0], *p['xz']] for p in sites],
        'roads': roads,
        'rivers': lines['rivers'],
    }


def film_data(path):
    """Attach the recorder's chapters and corresponding camera and aim marks."""
    source = (ROOT/'src/world/flight_path.gd').read_text()
    shots = ast.literal_eval(source.split('const SHOTS := ')[1].split('const REGIONS')[0])
    marks = {title: coords for title, _, _, *coords in shots.values()}
    raw = subprocess.check_output([
        'ffprobe', '-v', 'error', '-show_chapters', '-of', 'json', str(path)
    ])
    stops = []
    for chapter in json.loads(raw)['chapters']:
        title = chapter['tags']['title']
        stops.append({
            'title': title, 'start': float(chapter['start_time']),
            'end': float(chapter['end_time']), 'points': marks[title]
        })
    if not stops:
        raise ValueError('Use an MP4 with location chapters produced by film.py')
    return {'clips': stops, 'mp4': b64encode(path.read_bytes()).decode()}


def build(work, output, movie=None, before=None):
    engine = HERE/'node_modules'
    bundle = subprocess.check_output([
        str(engine/'.bin/esbuild'), 'view.js', '--bundle', '--minify'
    ], cwd=HERE).decode()
    survey = survey_data(work)
    if before:
        old = np.fromfile(before, '<f4').reshape(2048, 1024)
        buf = BytesIO()
        relief(field=old).save(buf, format='PNG')
        survey['before'] = {
            'map': b64encode(buf.getvalue()).decode(), 'elev': elevations(old)
        }
    if movie:
        survey['film'] = film_data(movie)
    data = json.dumps(survey, separators=(',', ':')).replace('</', r'<\/')
    template = (HERE/'index.html').read_text()
    template = template.replace('/*LICENSE*/', (engine/'three/LICENSE').read_text())
    template = template.replace('/*FILM*/', (HERE/'film.css').read_text() if movie else '')
    template = template.replace('/*PROFILE*/', (HERE/'profile.css').read_text())
    template = template.replace('/*SPLIT*/', (HERE/'compare.css').read_text() if before else '')
    page = template.replace('/*DATA*/', data).replace('/*JS*/', bundle.replace('</script>', r'<\/script>'))
    output.write_text(page)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('work', type=Path, help='Survey output directory')
    parser.add_argument('output', type=Path, help='Destination HTML file')
    parser.add_argument('--movie', type=Path, help='Embed a chaptered game recording')
    parser.add_argument('--before', type=Path, help='Earlier 8 m survey.f32 for a terrain comparison')
    args = parser.parse_args()
    build(args.work, args.output, args.movie, args.before)
