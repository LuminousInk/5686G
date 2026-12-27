// Prepare private owner GLBs in isolation. Keep all rigged original meshes.
import { NodeIO, Logger, Verbosity } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { dedup, prune, simplify, weld, textureCompress } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';
import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import { join, resolve } from 'node:path';
import sharp from 'sharp';

const [dir, cook, ...requested] = process.argv.slice(2);
if (!cook || resolve(dir) === resolve(cook)) throw new Error('Use prepare.mjs SOURCE STAGING_DIR [number ...]');
const output = join(cook, 'lone_kit');
const records = JSON.parse(await readFile(join(dir, 'verified.json')));
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).setLogger(new Logger(Verbosity.WARN));
sharp.concurrency(1);
await MeshoptSimplifier.ready;

function count(doc) {
  let total = 0;
  for (const mesh of doc.getRoot().listMeshes()) {
    for (const p of mesh.listPrimitives()) {
      total += (p.getIndices() || p.getAttribute('POSITION')).getCount() / 3;
    }
  }
  return Math.round(total);
}

const priority = new Set([33, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 51, 54, 55, 79]);
for (const key of requested.length ? requested : Object.keys(records)) {
  const id = Number(key);
  const entry = records[id];
  if (!Number.isInteger(id) || !entry) throw new Error('Unknown slot '+key);
  const stem = String(id).padStart(2, '0');
  const source = join(dir, 'original', stem+'.glb');
  const target = join(output, stem);
  const file = join(target, 'model.glb');
  const hash = createHash('sha256').update(await readFile(source)).digest('hex');
  if (entry.sha256 !== hash) throw new Error('Checksum mismatch on '+stem);
  await mkdir(target, {recursive:true});
  if (entry.skins || entry.license.includes('-ND') || entry.animations.length) {
    await copyFile(source, file);
    console.log(stem, 'source copied');
    continue;
  }
  const doc = await io.read(source);
  const before = count(doc);
  const extent = priority.has(id) ? 2048 : entry.materials > 6 || id >= 61 || id === 34 ? 512 : 1024;
  const goal = id === 55 ? 128000 : id === 52 ? 120000 : priority.has(id) || id <= 37 ? 64000 : 42000;
  const scale = Math.min(goal / before, 1);
  const operations = [];
  if (scale < .78) {
    operations.push(dedup(), weld(), simplify({simplifier:MeshoptSimplifier, ratio:scale,
      error:id === 55 ? .002 : .004}), prune({keepLeaves:true}));
  }
  if (doc.getRoot().listTextures().some(t => Math.max(...(t.getSize() || [])) > extent)) {
    operations.push(textureCompress({encoder:sharp, resize:[extent,extent], quality:92}));
  }
  if (operations.length === 0) {
    await copyFile(source, file);
  } else {
    await doc.transform(...operations);
    await io.write(file, doc);
  }
  const after = count(doc);
  const receipt = {before, after, texture_limit:extent, processed:operations.length > 0};
  await writeFile(join(cook, 'prep-'+stem+'.json'), JSON.stringify(receipt)+'\n');
  console.log(stem, before, after, extent);
}
