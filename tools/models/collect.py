"""Extract verified downloads by content, independently of gallery sorting or ZIP order."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json
import struct
from zipfile import ZipFile
from zlib import crc32

# Only local slot selectors are committed. No credentials, archive URLs or owner files.
# The complete SHA-256 and size in the owner's downloaded index verify the bytes.
SLOTS = (
    0x8fdca10d, 0x5b3de43c, 0xfff1dc13, 0x4c2a6f3e, 0x2a49995c, 0x5be4ee00, 0xa486c277, 0x988b75df,
    0x9e7fc2e2, 0x2ec2d444, 0x10fef641, 0x82086102, 0x62f78a6f, 0x96564ab7, 0xb3ca917e, 0xf51ea735,
    0x2a71cfb1, 0x09973f4b, 0x9c75ee7f, 0xab07a468, 0x00716713, 0xa6800404, 0xa6fbb78f, 0x3a879ab6,
    0x12120bd0, 0x7347cf2e, 0x45789903, 0x48ad981f, 0x1c34b855, 0xc6bd936a, 0x666bda31, 0x5f2520cf,
    0x64d63234, 0x97736b64, 0x729ba3be, 0xd58d11bf, 0xa7e71d33, 0x90bb7b20, 0xac3fd1af, 0xbe480525,
    0x4f4c1c4b, 0xa7a5d096, 0xdc3edb19, 0xed3afd5f, 0x5309ee11, 0xe2aacd3c, 0x0dea4969, 0xa6fd4c8e,
    0x90683e68, 0x8dd390aa, 0xc9a85c87, 0x63c87b7f, 0x630abffa, 0x7cb828e1, 0x2fe3cc37, 0x6ee8321b,
    0x6680e067, 0x68cb3cc9, 0x88757d5e, 0x458ffb3a, 0x5c534f32, 0xbf11119a, 0x6953d605, 0x5dcb6c61,
    0xfa10b986, 0x8577dab7, 0xdcd0bea7, 0xa272e2d8, 0x04761bc7, 0xa6f73281, 0x1dc3fcf1, 0xf5c17081,
    0x2fe13753, 0x71728c29, 0xad953a6c, 0x2de315f0, 0xe5ca481d, 0x1d4fd588, 0x579cae4c, 0x6fb1e417,
    0x50dc88a4,
)


def read_catalog(file):
    payload = json.loads(file.read_text(encoding='utf-8-sig'))
    items = payload if isinstance(payload, list) else payload.get('models', payload.get('assets', []))
    by_digest = {}
    for row in items:
        if row.get('verifiedDownload'):
            info = row['verifiedDownload']
            record = dict(uid=info['uid'], title=row['name'], source_creator=info['creator'],
                          source_sha256=info['sha256'], source_bytes=info['bytes'], listing_license=row['license'],
                          source_url=row['url'], triangles=info.get('triangles', 0))
        elif row.get('source_sha256') and row.get('source_bytes'):
            record = row
        else:
            continue
        key = crc32(record['uid'].encode('ascii'))
        if key in SLOTS:
            by_digest[record['source_sha256']] = SLOTS.index(key), record
    if len(by_digest) != len({slot for slot, _ in by_digest.values()}):
        raise ValueError('Ambiguous asset IDs in the download index')
    return by_digest


def describe(raw, record, label):
    if len(raw) != record['source_bytes'] or raw[:4] != b'glTF':
        raise ValueError(f'Incorrect size or signature for {label}')
    doc = json.loads(raw[20:20+struct.unpack_from('<I', raw, 12)[0]])
    for key in ('images', 'buffers'):
        for obj in doc.get(key, []):
            if 'uri' in obj and not obj['uri'].startswith('data:'):
                raise ValueError(f'External path in {label}')
    return dict(name=record['title'], author=record['source_creator'], uid=record['uid'],
                source=record['source_url'], license=record['listing_license'],
                item=label, sha256=record['source_sha256'], ts=record.get('triangles', 0),
                skins=len(doc.get('skins', [])), materials=len(doc.get('materials', [])),
                animations=[a.get('name', '') for a in doc.get('animations', [])])


def collect(catalog, folder, output):
    table = read_catalog(catalog)
    original = output/'original'
    original.mkdir(parents=True, exist_ok=True)
    verified = {}
    for file in sorted(folder.glob('*.zip')):
        with ZipFile(file) as bundle:
            for item in bundle.infolist():
                if not item.filename.lower().endswith('.glb') or item.file_size > 150_000_000:
                    continue
                raw = bundle.read(item)
                match = table.get(sha256(raw).hexdigest())
                if not match:
                    continue
                slot, record = match
                if slot in verified:
                    continue
                label = Path(item.filename).name
                verified[slot] = describe(raw, record, label)
                path = original/f'{slot:02}.glb'
                path.write_bytes(raw)
                receipts = [p for p in bundle.namelist() if label in p and p.endswith('.json')]
                if receipts:
                    path.with_suffix('.receipt.json').write_bytes(bundle.read(receipts[0]))
    if not verified:
        raise ValueError('No downloaded GLB matches this index')
    (output/'verified.json').write_text(json.dumps(verified, indent=2, sort_keys=True)+'\n')
    missing = sorted(set(range(len(SLOTS))) - set(verified))
    print(len(verified), 'verified files. Absent slots', missing)


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('catalog', type=Path, help='Downloaded asset index JSON or gallery assets.json')
    cli.add_argument('archives', type=Path, help='Directory of the original ZIPs')
    cli.add_argument('output', type=Path, help='Private scratch directory outside this repository')
    args = cli.parse_args()
    if args.output.resolve().is_relative_to(Path(__file__).resolve().parents[2]):
        cli.error('Place extracted files outside the repository')
    collect(args.catalog, args.archives, args.output)
