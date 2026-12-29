// The publisher uses one normalized tree per GLB. Keep the complete close
// mesh and its material, then select smaller subsets of its own triangles.
import { canopy } from "./canopy.mjs";
import { createHash } from "node:crypto";
import { readFile, mkdir } from "node:fs/promises";
import { join } from "node:path";
import { NodeIO } from "@gltf-transform/core";
import { MeshoptSimplifier as simplify } from "meshoptimizer";

const [source, dest, catalog] = process.argv.slice(2);
const spec = JSON.parse(await readFile(catalog));
const limits = [23100, 6950];
const io = new NodeIO();
await simplify.ready;
await mkdir(dest, { recursive: true });

function normalize(points) {
  let bottom = 0, top = 0;
  for (let i = 1; i < points.length / 3; i++) {
    if (points[i * 3 + 1] < points[bottom * 3 + 1]) bottom = i;
    if (points[i * 3 + 1] > points[top * 3 + 1]) top = i;
  }
  const y = points[bottom * 3 + 1], h = points[top * 3 + 1] - y;
  // The actual trunk can be very far from the centre of a leaning crown.
  let left = Infinity, right = -Infinity, front = Infinity, back = -Infinity;
  for (let i = 0; i < points.length; i += 3) {
    if (points[i + 1] > y + 0.041 * h) continue;
    left = Math.min(left, points[i]);
    right = Math.max(right, points[i]);
    front = Math.min(front, points[i + 2]);
    back = Math.max(back, points[i + 2]);
  }
  const root = [(left + right) / 2, y, (front + back) / 2];
  for (let i = 0; i < points.length; i++) points[i] = (points[i] - root[i % 3]) / h;
  const locked = new Uint8Array(points.length / 3);
  locked[bottom] = locked[top] = 1;
  return locked;
}

function addLevel(doc, src, indices, level) {
  const packed = indices.slice();
  const [remap, count] = simplify.compactMesh(packed);
  const geometry = doc.createPrimitive().setMaterial(src.getMaterial());
  geometry.setIndices(src.getIndices().clone().setArray(packed));
  for (const key of src.listSemantics()) {
    const attr = src.getAttribute(key);
    const width = attr.getElementSize(), data = attr.getArray();
    const small = new data.constructor(count * width);
    for (let i = 0; i < remap.length; i++) {
      const at = remap[i];
      if (at >= count) continue;
      for (let k = 0; k < width; k++) small[at * width + k] = data[i * width + k];
    }
    geometry.setAttribute(key, attr.clone().setArray(small));
  }
  const name = "TreeLOD" + level;
  const mesh = doc.createMesh(name).addPrimitive(geometry);
  doc.getRoot().listScenes()[0].addChild(doc.createNode(name).setMesh(mesh));
}

for (const [id, entry] of Object.entries(spec.models).sort()) {
  const bytes = await readFile(join(source, entry.file));
  if (createHash("sha256").update(bytes).digest("hex") !== entry.sha256)
    throw new Error("Source mismatch for " + entry.file);
  const doc = await io.readBinary(bytes);
  const mesh = doc.getRoot().listMeshes()[0];
  const src = mesh.listPrimitives()[0];
  const original = doc.getRoot().listNodes().find(node => node.getMesh() === mesh);
  original.setName("TreeLOD0");
  mesh.setName("TreeLOD0");
  const points = src.getAttribute("POSITION").getArray();
  const locked = normalize(points);
  await canopy(src, join(dest,id));
  const uv = src.getAttribute("TEXCOORD_0").getArray();
  const n = src.getAttribute("NORMAL").getArray();
  const data = new Float32Array(5 * points.length / 3);
  for (let i = 0; i < points.length / 3; i++)
    data.set([n[i*3], n[i*3+1], n[i*3+2], uv[2*i], uv[2*i+1]], 5*i);

  let indices = new Uint32Array(src.getIndices().getArray());
  const counts = [indices.length / 3];
  for (const target of limits) {
    [indices] = simplify.simplifyWithAttributes(indices, points, 3, data, 5,
      [.008, .008, .008, .060, .060], locked, target * 3, 1,
      ["Permissive", "RegularizeLight", "Prune"]);
    if (indices.length < target * 1.5 || indices.length > target * 3.05)
      throw new Error("Unexpected simplification for " + entry.file);
    addLevel(doc, src, indices, counts.length);
    counts.push(indices.length / 3);
  }
  await io.write(join(dest, id + ".glb"), doc);
  console.log(entry.file, counts.join(" / "));
}
