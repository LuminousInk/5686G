// Decode the pinned source geometry and texture encodings for the Godot importer.
// All inputs are local. Keep every source child and transform at 1:1 scale.
import {NodeIO, getBounds} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {dequantize} from '@gltf-transform/functions';
import {MeshoptDecoder} from 'meshoptimizer';
import sharp from 'sharp';
import {createRequire} from 'node:module';
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {join} from 'node:path';

const require = createRequire(import.meta.url);
const basis = await require('./basis.cjs')();
basis.initializeBasis();
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS)
    .registerDependencies({'meshopt.decoder': MeshoptDecoder});
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const root = process.argv[2];
const hashes = new Map(readFileSync(new URL('SHA256SUMS', import.meta.url), 'utf8')
    .trim().split(/\r?\n/).map(line => line.split(/ +/).reverse()));
mkdirSync(join(root, 'models'), {recursive: true});

for (const [path, inputHash] of hashes) {
    if (!path.startsWith('inputs/')) continue;
    const name = path.slice(7, -4);
    const targetHash = hashes.get('models/' + name + '.glb');
    const source = readFileSync(join(root, 'inputs', name + '.glb'));
    if (sha(source) !== inputHash) throw Error('Source mismatch: ' + name);
    const d = await io.readBinary(source);
    await d.transform(dequantize());
    for (const texture of d.getRoot().listTextures()) {
        if (texture.getMimeType() !== 'image/ktx2') continue;
        const file = new basis.KTX2File(texture.getImage());
        try {
            const width = file.getWidth(), height = file.getHeight();
            if (Math.max(width, height) > 2048 || !file.startTranscoding()) throw Error(name);
            const rgba32 = 13;
            const pixels = new Uint8Array(file.getImageTranscodedSizeInBytes(0, 0, 0, rgba32));
            if (!file.transcodeImage(pixels, 0, 0, 0, rgba32, 0, -1, -1)) throw Error(name);
            const png = await sharp(pixels, {raw: {width, height, channels: 4}}).png().toBuffer();
            texture.setImage(png).setMimeType('image/png');
        } finally {
            file.close();
            file.delete();
        }
    }
    const decoded = ['KHR_texture_basisu', 'EXT_meshopt_compression', 'KHR_mesh_quantization'];
    for (const e of d.getRoot().listExtensionsUsed()) {
        if (decoded.includes(e.extensionName)) e.dispose();
    }
    const scene = d.getRoot().listScenes()[0];
    const {min, max} = getBounds(scene);
    const offset = max.map((v, i) => i === 1 ? -min[i] : -(min[i] + v) / 2);
    const anchor = d.createNode('Contact').setTranslation(offset);
    for (const child of scene.listChildren()) anchor.addChild(child);
    scene.addChild(anchor);
    const blob = await io.writeBinary(d);
    if (sha(blob) !== targetHash) throw Error('Conversion mismatch: ' + name);
    writeFileSync(join(root, 'models', name + '.glb'), blob);
    console.log(name, targetHash);
}
