// Select existing source subtrees. Bake their original world pose and the
// archive's single 0.28 m/stud conversion, never fit a model to a desired box.
import { createHash } from 'node:crypto'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join as path } from 'node:path'
import { Document, Logger, NodeIO, getBounds } from '@gltf-transform/core'
import { copyToDocument, dedup, dequantize, flatten, join, prune, weld } from '@gltf-transform/functions'

const [input, out, recipe] = process.argv.slice(2)
if (!recipe) throw Error('Expected source directory, output directory and parts.json')
const { packs, cutouts } = JSON.parse(readFileSync(recipe))
const io = new NodeIO()
const sha = data => createHash('sha256').update(data).digest('hex')
const report = {}
const triangles = root => root.listMeshes().flatMap(m => m.listPrimitives()).reduce(
  (total, p) => total + (p.getIndices()?.getCount() ?? p.getAttribute('POSITION').getCount()) / 3, 0)

function fixCoverage(root, key) {
  let mapped = 0
  for (const material of root.listMaterials()) {
    const texture = material.getBaseColorTexture()
    if (texture) {
      mapped++
      // The source exporter writes OPAQUE even for leaf and wire cutouts.
      // Other alpha channels store material data. Only use reviewed sheets.
      const threshold = cutouts[sha(texture.getImage())]
      if (threshold) material.setAlphaMode('MASK').setAlphaCutoff(threshold)
    } else if (material.getBaseColorFactor()[3] < 0.5) {
      material.setAlphaMode('BLEND') // tinted cockpit glazing
    } else {
      throw Error('Unexpected bare surface on ' + key)
    }
  }
  if (!mapped) throw Error('Missing albedo on ' + key)
}

async function select(src, key, spec) {
  const all = src.getRoot().listNodes()
  const original = all[spec.node]
  const doc = new Document().setLogger(new Logger(Logger.Verbosity.ERROR))
  const mapping = copyToDocument(doc, src, [original])
  const node = mapping.get(original)
  const scene = doc.createScene(key)
  const root = doc.getRoot()
  root.setDefaultScene(scene)
  scene.addChild(node)
  node.setMatrix(original.getWorldMatrix())
  // Invisible collision proxies are not part of the visible source mesh.
  for (const index of spec.omit ?? []) mapping.get(all[index]).dispose()
  await doc.transform(prune({keepAttributes:true}), dequantize())
  const { min, max } = getBounds(scene)
  const size = max.map((v,i) => Number(((v - min[i]) * .28).toFixed(5)))
  const offset = max.map((v,i) => .28 * (i === 1 ? -min[i] : -(min[i] + v) / 2))
  const base = doc.createNode('Metres').setScale([.28,.28,.28]).setTranslation(offset)
  scene.removeChild(node)
  base.addChild(node)
  scene.addChild(base)
  const count = triangles(root)
  await doc.transform(flatten(), dedup(), join(), weld(), prune({keepAttributes:true}))
  const bounds = getBounds(scene)
  if (!Number.isFinite(count) || !count || triangles(root) !== count) throw Error('Topology changed on ' + key)
  for (let i = 0; i < 3; i++) {
    const lo = i === 1 ? 0 : -size[i] / 2
    if (Math.abs(bounds.min[i] - lo) > .002 || Math.abs(bounds.max[i] - lo - size[i]) > .002) {
      throw Error('Metre bounds changed on ' + key)
    }
  }
  fixCoverage(root, key)
  const data = await io.writeBinary(doc)
  writeFileSync(path(out, key + '.glb'), data)
  return {size, triangles:count, collision:spec.collision ?? 'surface', sha256:sha(data)}
}

mkdirSync(out, {recursive:true})
for (const [id, source] of Object.entries(packs)) {
  const blob = readFileSync(path(input, id + '.glb'))
  if (sha(blob) !== source.sha256) throw Error('Unexpected source bytes ' + id)
  const src = await io.readBinary(blob)
  for (const [key, spec] of Object.entries(source.parts)) {
    if (!/^[a-z][a-z_0-9]+$/.test(key) || report[key]) throw Error('Invalid part key ' + key)
    const part = await select(src, key, spec)
    report[key] = {id, node:spec.node, grade:source.grade, ...part}
  }
  console.log('Checked', id, Object.keys(source.parts).length)
}
writeFileSync(path(out, 'parts.json'), JSON.stringify(report, null, 2) + '\n')
