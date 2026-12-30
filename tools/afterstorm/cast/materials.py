"""Convert the source diffuse, tangent and specular sheets into weathered PBR maps.

The color, normal and roughness fields share the same underlying wear. Keep the
skin tones of each performer. Caked damp clay at the hem is handled in body.py.
"""
from io import BytesIO
from zlib import crc32

import numpy as np
from PIL import Image

FOREGROUND = {"foreman", "dealer", "raider", "ghoul", "vance", "heavy"}
TINT = {
    "foreman": (1.13, .99, .87), "dealer": (.94, .97, 1.12),
    "raider": (1.05, .85, .76), "heavy": (.95, .84, .81), "ghoul": (1.05, 1., .87),
    "reyes": (1.02, .90, .74), "rusk": (.87, .85, .78), "vance": (.95, .89, .84),
}


def clamp(x):
    return np.clip(x, 0., 1.)


def blend(a, b, t):
    return a + (b-a)*t


def image(values):
    return Image.fromarray((clamp(values)*255 + .5).astype('uint8'))


def compress(picture, quality):
    out = BytesIO()
    if picture.mode == "RGBA":
        picture.save(out, format="PNG", compress_level=6)
        return "image/png", out.getvalue()
    picture.save(out, format="JPEG", quality=quality, subsampling=0)
    return "image/jpeg", out.getvalue()


def read(path, limit, mode):
    with Image.open(path) as raw:
        size = tuple(max(4, round(v*min(1, limit/max(raw.size)))) for v in raw.size)
        return np.asarray(raw.convert(mode).resize(size, Image.Resampling.LANCZOS), np.float32) / 255


def grit(rng, size):
    # Yard dust mottling at multiple scales, in textile space.
    field = np.zeros(size, np.float32)
    for n, s in [(7, .35), (17, .29), (47, .22), (120, .14)]:
        tile = Image.fromarray((rng.random((n, n))*255).astype("uint8"))
        field += np.array(tile.resize(size[::-1], Image.Resampling.BICUBIC), np.float32)*(s/255)
    return clamp((field-.42)*4.4)


def alpha_maps(cache, part):
    color = read(cache/(part+"_color.tga"), 384, "RGBA")
    # Give clear texels a dark fringe so the edges stay dark down the mip chain.
    solid = color[..., 3] > .35
    tint = color[solid, :3].mean(0) if solid.any() else [.3, .23, .15]
    color[~solid, :3] = tint
    color[..., :3] *= [.96, .92, .87]
    return {"base": compress(image(color), 0)}


def material(cache, part):
    actor = cache.name
    part = part.lower().removeprefix('a_')
    rng = np.random.default_rng(crc32((actor+part).encode()))
    if part == "glasses":
        part = "glasses_opacity"
    if "opacity" in part:
        return alpha_maps(cache, part)
    main = part in ("head", "body")
    face = part == "head"
    limit = (1024 if actor in FOREGROUND else 512) if main else 384
    color = read(cache/(part+"_color.tga"), limit, "RGB")
    normal = read(cache/(part+"_normal.tga"), limit, "RGB")
    spec = read(cache/(part+"_specular.tga"), limit, "L")
    r, g, b = np.moveaxis(color, -1, 0)
    bare = clamp((r-b-.08)*8) * clamp((r-g)*12) * clamp((g-.16)*6) if part == "body" else np.zeros_like(r)
    # Separate pale hands from the nearly white shirts on a number of models.
    if face:
        bare[:] = 1.
    skin = bare[..., None]
    grey = (r*.30 + g*.57 + b*.13)[..., None]
    grain = rng.normal(0, .013, size=grey.shape).astype(np.float32)
    dust = grit(rng, r.shape)[..., None]
    streak = grit(rng, r.shape)[..., None]
    lum = clamp((grey-.46)*2)
    # Desaturate the fabrics and compress the brightest factory whites.
    cloth = blend(grey, color, .63)*np.array(TINT.get(actor, (.96, .91, .85)), np.float32)
    cloth *= 1-.22*lum
    clay = np.array([.43, .34, .255], np.float32) * (.56 + .84*grey)
    cloth = blend(cloth, clay, dust*.40)
    cloth *= 1-.22*streak
    warm = blend(grey, color, .91)*np.array([.98, .955, .935], np.float32)
    warm = blend(warm, clay, .115*dust)
    if actor == "ghoul":
        # Cold ash, old burns, and white eyes for the damaged raiders.
        warm = blend(grey, warm, .23)*np.array([.86, .88, .78], np.float32)
        warm *= 1-.34*streak
        warm = blend(warm, np.array([.28, .13, .10], np.float32), .45*clamp((dust+streak-1.26)*3))
        if face:
            yy, xx = np.mgrid[0:len(r), 0:r.shape[1]]
            # All Rocketbox heads put a single mirrored eyeball at this UV.
            eye = ((xx/r.shape[1]-.274)**2 + (yy/len(r)-.934)**2 < .031**2)[..., None]
            warm = np.where(eye, np.array([.79, .78, .62], np.float32), warm)
    diffuse = blend(cloth, warm, skin) + grain*(1-.58*skin)

    # Resolve the original specular controls to a dielectric roughness response.
    # Most cloth is ~.78. Oily highlights are reserved for eyes, chapped lips and fittings.
    broad = blend(.79, .61, bare)
    rough = broad - .51*np.sqrt(clamp(spec)) + .10*dust[..., 0] + grain[..., 0]
    rough = np.clip(rough, .24, .94)
    # Directional micrograin. Preserve the larger wrinkles and seam normals.
    bump = normal[..., :2]*2-1
    bump += np.stack(np.gradient(grain[..., 0]), axis=-1)*blend(2.4, 1.45, skin)
    normal[..., :2] = bump * .5 + .5
    normal[..., 2] = np.sqrt(clamp(1 - (bump*bump).sum(axis=-1))) * .5 + .5
    lightweight = image(rough)
    lightweight.thumbnail((limit//2, limit//2), Image.Resampling.LANCZOS)
    return {
        "base": compress(image(diffuse), 91 if face else 86),
        "normal": compress(image(normal), 87),
        "roughness": compress(lightweight, 77),
    }
