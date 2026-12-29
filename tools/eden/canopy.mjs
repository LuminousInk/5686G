// Preserve the actual leaf coverage after the last geometric level. Rasterise
// the original indexed model in tree space, with no lighting or camera effects.
// Side, upslope and overhead views share the frame order in canopy.gdshader.
import { writeFile } from 'node:fs/promises';
import { PNG } from 'pngjs';

const size = 256, width = 8 * size, aa = 2, pixels = size * aa;
const bands = [[32, 0], [16, .50], [8, 1.12], [8, -.50]];

export async function canopy(src, dest) {
  // The original GLBs include zero or space padding in some image views.
  const bytes = Buffer.from(src.getMaterial().getBaseColorTexture().getImage());
  const end = bytes.lastIndexOf(Buffer.from('49454e44ae426082', 'hex')) + 8;
  if (end < bytes.length-3) throw new Error('Unexpected embedded PNG length');
  const texture = PNG.sync.read(bytes.subarray(0,end));
  const xyz = src.getAttribute('POSITION').getArray();
  const uv = src.getAttribute('TEXCOORD_0').getArray();
  const normal = src.getAttribute('NORMAL').getArray();
  const ids = src.getIndices().getArray();
  const points = new Float64Array(xyz.length);
  const albedo = new Uint8ClampedArray(4 * width * width);
  const directions = new Uint8ClampedArray(4 * width * width);
  const depth = new Float32Array(pixels ** 2);
  const index = new Int32Array(depth.length);
  const u = new Float32Array(depth.length);
  const v = new Float32Array(depth.length);
  let radius = .5;
  for (let i = 0; i < xyz.length; i += 3) {
    radius = Math.max(radius, Math.hypot(xyz[i], xyz[i+1]-.5, xyz[i+2]));
  }
  const extent = Math.ceil(radius * 214) / 100;

  // Orthographic depth test. Store the front surface and its barycentrics,
  // not the colour of every overdrawn leaf.
  function render(angle, tilt) {
    const ca = Math.cos(angle), sa = Math.sin(angle);
    const ct = Math.cos(tilt), st = Math.sin(tilt);
    for (let i = 0; i < xyz.length; i += 3) {
      const x = xyz[i], y = xyz[i+1]-.5, z = xyz[i+2];
      const forward = sa*x + ca*z;
      points[i] = pixels * (.5 + (ca*x-sa*z)/extent) - .5;
      points[i+1] = pixels * (.5 - (ct*y-st*forward)/extent) - .5;
      points[i+2] = ct*forward + st*y;
    }
    index.fill(-1);
    depth.fill(-Infinity);
    for (let j = 0; j < ids.length; j += 3) {
      const a = ids[j]*3, b = ids[j+1]*3, c = ids[j+2]*3;
      const x = points[a], y = points[a+1], z = points[a+2];
      const dx = points[b]-x, dy = points[b+1]-y, dz = points[b+2]-z;
      const ex = points[c]-x, ey = points[c+1]-y, ez = points[c+2]-z;
      const area = dx*ey - dy*ex;
      if (area >= -1e-12) continue;
      const left = Math.ceil(x + Math.min(0, dx, ex));
      const right = Math.floor(x + Math.max(0, dx, ex));
      const top = Math.ceil(y + Math.min(0, dy, ey));
      const bottom = Math.floor(y + Math.max(0, dy, ey));
      for (let k = top; k <= bottom; k++) {
        for (let h = left; h <= right; h++) {
          const r = ((h-x)*ey-(k-y)*ex)/area;
          if (r < 0 || r > 1) continue;
          const s = (dx*(k-y)-dy*(h-x))/area;
          if (s < 0 || r+s > 1) continue;
          const d = z + dz*r + ez*s, slot = h+k*pixels;
          if (d <= depth[slot]) continue;
          depth[slot] = d;
          index[slot] = j;
          u[slot] = r;
          v[slot] = s;
        }
      }
    }
  }

  function resolve(frame) {
    const start = frame%8*size + Math.floor(frame/8)*size*width;
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        let red = 0, green = 0, blue = 0, hits = 0, nx = 0, ny = 0, nz = 0;
        for (let iy = 0; iy < aa; iy++) {
          for (let ix = 0; ix < aa; ix++) {
            const k = x*aa+ix+(y*aa+iy)*pixels;
            const j = index[k];
            if (j === -1) continue;
            const a = ids[j], b = ids[j+1], c = ids[j+2];
            const r = u[k], s = v[k], t = 1-r-s;
            const px = uv[a*2]*t + uv[b*2]*r + uv[c*2]*s;
            const py = uv[a*2+1]*t + uv[b*2+1]*r + uv[c*2+1]*s;
            const texel = 4 * (Math.floor((px-Math.floor(px))*texture.width)
              + texture.width * Math.floor((py-Math.floor(py))*texture.height));
            red += texture.data[texel];
            green += texture.data[texel+1];
            blue += texture.data[texel+2];
            nx += normal[a*3]*t + normal[b*3]*r + normal[c*3]*s;
            ny += normal[a*3+1]*t + normal[b*3+1]*r + normal[c*3+1]*s;
            nz += normal[a*3+2]*t + normal[b*3+2]*r + normal[c*3+2]*s;
            hits++;
          }
        }
        if (hits === 0) continue;
        const at = (start+x+y*width)*4;
        albedo[at] = red/hits;
        albedo[at+1] = green/hits;
        albedo[at+2] = blue/hits;
        albedo[at+3] = hits*255/(aa*aa);
        const f = 127.5 / Math.max(.0001, Math.hypot(nx, ny, nz));
        directions[at] = 127.5 + nx*f;
        directions[at+1] = 127.5 + ny*f;
        directions[at+2] = 127.5 + nz*f;
        directions[at+3] = 255;
      }
    }
  }

  let frame = 0;
  for (const [count, tilt] of bands) {
    for (let i = 0; i < count; i++) {
      render(i * Math.PI*2/count, tilt);
      resolve(frame++);
    }
  }
  await writeFile(dest + '.color', albedo);
  await writeFile(dest + '.normal', directions);
  await writeFile(dest + '.extent', String(extent));
}
