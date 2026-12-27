"""Convert a private downloaded collection into an optional native desktop resource pack."""
from argparse import ArgumentParser
import hashlib
import json
from pathlib import Path
import re
from subprocess import run

from geometry import read, extent
from repair import repair


GODOT = '''config_version=5

[application]
config/features=PackedStringArray("4.6", "Forward Plus")
config/name="LoneStarArchive"
run/main_scene="res://lone_kit/root.tscn"

[threading]
worker_pool/max_threads=3

[importer_defaults]
texture={
"compress/mode": 2,
"mipmaps/generate": true
}
'''
EXPORT = '''[preset.0]
name="Linux"
platform="Linux"
runnable=true
export_filter="all_resources"
include_filter="lone_kit/*.json"
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=false
'''
CREDITS = '''LONE STAR  /  Local collection
Private owner playtest. No redistribution.
Source creators and listing terms follow. Original files remain in the owner's collection.
Numbers match Find a model and the printed field guide.
Models are converted into Godot resources. Placement, lighting and scale are local to this game.
Where indicated, the staging copies use lighter geometry, resized material maps or repaired rigging.
Share-alike adaptations keep their listed terms. No endorsement is implied.
'''
ROOT = Path(__file__).resolve().parents[2]
FITTINGS = {
    0: 'Fitted to the optional roof mount.',
    5: 'Fitted to the first-person rig and raider hands.',
    6: 'Fitted to the first-person rig and paired on the hood mount.',
    8: 'Fitted to the first-person rig.',
    10: 'Fitted to the first-person rig.',
    17: 'Separated the loose round from the display and fitted the first-person rig.',
    19: 'Animated with the gameplay skeleton, with local tint and equipment variants.',
    39: 'Selected a single vehicle from the archive display.',
    42: 'Removed the presentation floor.',
    43: 'Selected grounded parts for the crash site.',
    46: 'Fitted a local copy to the vehicle, separating the four wheels and adding steelwork.',
    48: 'Separated the signs for placement along the road.',
    54: 'Placed the shed, tyres, barrels and fences separately.',
    77: 'Separated the displayed turret variants.',
    78: 'Mounted a copy of the upper assembly on the vehicle gimbal.',
}


def credit(slot, row, changes):
    terms = row['license']
    license_url = ''
    if terms.startswith('CC BY'):
        slug = terms.split(' 4.0')[0][3:].lower()
        license_url = 'https://creativecommons.org/licenses/'+slug+'/4.0/'
    return '\n'.join(filter(None, [f"#{slot+1:02}   {row['name']} — {row['author']}", row['source'],
                                    terms, license_url, changes, FITTINGS.get(slot),
                                    'Original SHA-256  '+row['sha256']]))


def manifest(source, work):
    records = json.loads((source/'verified.json').read_text())
    rows, credits = {}, [CREDITS]
    folder = work/'lone_kit'
    for file in sorted(folder.glob('*/model.glb')):
        slot = int(file.parent.name)
        row = records[str(slot)]
        doc, blob = read(file)
        changes = []
        receipt = work/f'prep-{slot:02}.json'
        if receipt.exists():
            step = json.loads(receipt.read_text())
            if step['processed']:
                changes.append('Reduced geometry or material map size')
        repaired = repair(slot, file, doc, blob)
        if slot in (25, 57) and (repaired or hashlib.sha256(file.read_bytes()).hexdigest() != row['sha256']):
            changes.append('Repaired detached skin binding')
        if '-ND' in row['license'] and hashlib.sha256(file.read_bytes()).hexdigest() != row['sha256']:
            raise ValueError('Expected the unmodified source in slot '+str(slot))
        motion = [animation.get('name', '') for animation in doc.get('animations', [])]
        if motion != row['animations']:
            raise ValueError('Changed animation list in slot '+str(slot))
        if not changes:
            changes.append('Original GLB supplied directly to Godot')
        rows[str(slot)] = {'name': row['name'], 'creator': row['author'], 'license': row['license'],
                           'bounds': extent(doc, blob), 'animations': motion}
        credits.append(credit(slot, row, '. '.join(changes)+'.'))
        print(slot, row['name'], [round(n, 4) for n in rows[str(slot)]['bounds'][3:]], flush=True)
    if not rows:
        raise ValueError('No staged models')
    (folder/'index.json').write_text(json.dumps(dict(version=1, models=rows), indent=2)+'\n')
    (work.parent/'Model-Credits.txt').write_text('\n\n'.join(credits)+'\n', encoding='utf-8')
    print(len(rows), 'staged models,', sum(len(r['animations']) for r in rows.values()), 'clips')


def resource_ids(work, namespace="lone_kit"):
    """The base game owns uid_cache.bin. Give the sidecar its own texture map."""
    folder = work / namespace
    assets = {}
    for file in sorted(folder.glob('*/*.import')):
        rel = file.with_suffix('').relative_to(folder)
        if rel.suffix.lower() not in {'.jpg', '.png', '.jpeg', '.webp'}:
            continue
        match = re.search(r'^uid="(uid://[a-z0-9]+)"', file.read_text(), re.MULTILINE)
        if not match:
            raise ValueError(f'Imported texture has no UID {rel}')
        key = match[1]
        if key in assets:
            raise ValueError(f'Duplicate texture UID {rel} and {assets[key]}')
        assets[key] = rel.as_posix()
    index = folder / 'index.json'
    data = json.loads(index.read_text())
    data['textures'] = assets
    index.write_text(json.dumps(data, indent=2)+'\n')
    print(len(assets), 'texture references')


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('source', type=Path, help='Directory with verified.json and original/')
    cli.add_argument('output', type=Path, help='Private work directory, separate from source and repository')
    cli.add_argument('--godot', default='godot', help='Godot 4.6 editor')
    cli.add_argument('--staged', action='store_true', help='Reuse the prepared GLBs and rebuild their bounds')
    cli.add_argument('--index-only', action='store_true', help='Stop before importing')
    args = cli.parse_args()
    output, source = args.output.resolve(), args.source.resolve()
    if output.is_relative_to(ROOT) or output == source:
        cli.error('Use a separate output directory outside Git')
    work = output/'cook'
    folder = work/'lone_kit'
    folder.mkdir(parents=True, exist_ok=True)
    (work/'project.godot').write_text(GODOT)
    (work/'export_presets.cfg').write_text(EXPORT)
    (folder/'root.tscn').write_text('[gd_scene format=3]\n\n[node name="Collection" type="Node3D"]\n')
    if not args.staged:
        run(['node', str(Path(__file__).with_name('prepare.mjs')), str(source), str(work)], check=True)
    manifest(source, work)
    if args.index_only:
        return
    exe = [args.godot, '--headless', '--path', str(work)]
    run(exe + ['--import'], check=True)
    for glb in folder.glob('*/model.glb'):
        if not glb.with_suffix('.glb.import').is_file():
            raise ValueError('Missing import for '+str(glb))
    resource_ids(work)
    pack = output/'LoneStarModels.pck'
    run(exe + ['--export-pack', 'Linux', str(pack)], check=True)
    print(pack, pack.stat().st_size, 'bytes')


if __name__ == '__main__':
    main()
