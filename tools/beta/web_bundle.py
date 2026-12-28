"""Prepare the owner-only static site's game files from a Godot Web export.

Run with the export directory containing lone.html and the destination play/
folder. The loader only requests the binaries after the visitor chooses Play.
Do not publish the owner's scenery or recordings to a public site.
"""
from argparse import ArgumentParser
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil

BLOCK = 8 * 1024 * 1024


def bundle(path, target):
    """Compress and hash independent blocks for retries and browser caching."""
    pieces = []
    size = 0
    with path.open('rb') as stream:
        while block := stream.read(BLOCK):
            digest = hashlib.sha256(block).hexdigest()
            body = gzip.compress(block, compresslevel=6, mtime=0)
            name = digest[:24]+'.bin'
            (target/name).write_bytes(body)
            pieces.append(dict(file=name, sha256=digest, size=len(block), packed=len(body)))
            size += len(block)
    if not pieces:
        raise ValueError('Empty web export file '+path.name)
    print(path.name, size, 'bytes in', len(pieces), 'parts')
    return dict(name=path.name, size=size, parts=pieces)


def build(source, output):
    html = (source/'lone.html').read_text()
    config = json.loads(re.search(r'^const GODOT_CONFIG = (\{.*\});', html, re.M)[1])
    if config['executable']!='lone' or len(config.get('gdextensionLibs',[]))!=2:
        raise ValueError('Expected a Lone Star Web export with Terrain3D and LimboAI')
    target = output/'chunks'
    target.mkdir(parents=True, exist_ok=True)
    scripts = ['lone.js', 'lone.audio.position.worklet.js', 'lone.audio.worklet.js']
    for f in scripts:
        shutil.copy2(source/f,output/f)
    libs = config['gdextensionLibs']
    if any(not name.endswith('.nothreads.wasm') or Path(name).name!=name for name in libs):
        raise ValueError('Select the single-threaded Web extensions')
    files = [bundle(source/f,target) for f in ('lone.wasm','lone.side.wasm',*libs,'lone.pck')]
    size = sum(part['packed'] for obj in files for part in obj['parts'])
    manifest = dict(version=1, extensions=libs, packed=size, files=files)
    (output/'bundle.json').write_text(json.dumps(manifest, separators=(',',':'))+'\n')
    keep = {part['file'] for obj in files for part in obj['parts']}
    for part in target.glob('*.bin'):
        if part.name not in keep and re.fullmatch('[0-9a-f]{24}\\.bin',part.name):
            part.unlink()
    print('Game payload', round(size/(1024*1024),1), 'MiB')


if __name__=='__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    build(args.source,args.output)
