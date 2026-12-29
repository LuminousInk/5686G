// Run only on the hash-checked Mesh2Motion stream in prepare.py's temporary
// directory. Keep all node, accessor, skin, channel and sampler data intact.
import { MeshoptDecoder } from "./meshopt_decoder.mjs"
import { readFileSync, writeFileSync } from "node:fs"
import { strict as assert } from "node:assert"

const ext = "EXT_meshopt_compression"
const source = readFileSync(0)
const start = 20 + source.readUInt32LE(12)
const doc = JSON.parse(source.toString("utf8", 20, start))
assert.equal(source.readUInt32LE(0), 0x46546c67)
assert.equal(source.readUInt32LE(4), 2)
assert.equal(source.readUInt32LE(8), source.length)
assert.equal(source.readUInt32LE(16), 0x4e4f534a)
assert.equal(source.readUInt32LE(start + 4), 0x004e4942)
assert.deepEqual(doc.extensionsUsed, [ext])
assert.deepEqual(doc.extensionsRequired, [ext])
assert.equal(doc.buffers.length, 2)
assert.equal(doc.buffers[1].extensions[ext].fallback, true)
const data = source.subarray(start + 8)
assert.equal(data.length, source.readUInt32LE(start))
const expanded = Buffer.alloc(doc.buffers[1].byteLength)
assert.equal(expanded.length % 4, 0)
await MeshoptDecoder.ready
for (const view of doc.bufferViews) {
    assert.deepEqual(Object.keys(view.extensions), [ext])
    const d = view.extensions[ext]
    assert.equal(d.buffer, 0)
    assert.equal(view.buffer, 1)
    assert.equal(d.count * d.byteStride, view.byteLength)
    const input = data.subarray(d.byteOffset, d.byteOffset + d.byteLength)
    const output = expanded.subarray(view.byteOffset, view.byteOffset + view.byteLength)
    assert.equal(input.length, d.byteLength)
    assert.equal(output.length, view.byteLength)
    MeshoptDecoder.decodeGltfBuffer(output, d.count, d.byteStride, input, d.mode, d.filter)
    delete view.extensions
    view.buffer = 0
}
doc.buffers = [{ byteLength: expanded.length }]
delete doc.extensionsUsed
delete doc.extensionsRequired
const json = Buffer.from(JSON.stringify(doc))
const chunk = Buffer.alloc(Math.ceil(json.length / 4) * 4, 32)
json.copy(chunk)
const header = Buffer.alloc(20)
const total = 28 + chunk.length + expanded.length
const fields = [0x46546c67, 2, total, chunk.length, 0x4e4f534a]
fields.forEach((value, i) => header.writeUInt32LE(value, i * 4))
const bin = Buffer.alloc(8)
bin.writeUInt32LE(expanded.length, 0)
bin.writeUInt32LE(0x004e4942, 4)
writeFileSync(1, Buffer.concat([header, chunk, bin, expanded]))
