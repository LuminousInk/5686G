// Simplify a pinned glTF scan in the external rebuild cache.
import fs from "node:fs"
import { createRequire } from "node:module"
import { resolve } from "node:path"

const cache = resolve(process.argv[2])
const require = createRequire(resolve(cache, "package.json"))
if (require("meshoptimizer/package.json").version !== "0.24.0") {
    throw new Error("Install meshoptimizer 0.24.0 in the rebuild cache")
}
const { MeshoptSimplifier } = require("meshoptimizer")
await MeshoptSimplifier.ready

const scene = JSON.parse(fs.readFileSync(resolve(cache, "rock_face_01.gltf")))
const binary = fs.readFileSync(resolve(cache, "rock_face_01.bin"))
function view(index, Format) {
    const block = scene.bufferViews[index]
    return new Format(
        binary.buffer,
        binary.byteOffset + block.byteOffset,
        block.byteLength / Format.BYTES_PER_ELEMENT,
    )
}

const p = view(0, Float32Array)
const normal = view(1, Float32Array)
const uv = view(2, Float32Array)
const indices = new Uint32Array(view(3, Uint16Array))

// Give UV seams a higher weight than creases in the original normals.
// The distant cliff outline is less sensitive to simplification than its seams.
const features = new Float32Array(5 * uv.length / 2)
for (let i = 0; i < uv.length / 2; i++) {
    features.set(normal.subarray(i * 3, i * 3 + 3), i * 5)
    features.set(uv.subarray(i * 2, i * 2 + 2), i * 5 + 3)
}
const [faces, error] = MeshoptSimplifier.simplifyWithAttributes(
    indices, p, 3, features, 5, [.13, .13, .13, 2, 2], null, 3 * 678, 1,
)
fs.writeFileSync(resolve(cache, "reduced.bin"), faces)
console.log("Triangles", faces.length / 3, "geometric error", error)
