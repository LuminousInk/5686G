"""Denoise in linear space and dilate the filtered texels into chart gutters."""
from pathlib import Path
import os
import sys
import subprocess
import OpenEXR
import numpy as np
from scipy.ndimage import distance_transform_edt

cache = Path(sys.argv[1])
dest = Path("src/rendering/baked")
dest.mkdir(parents=True,exist_ok=True)


def denoise(arr):
    h,w,_ = arr.shape
    with (cache/"source.pfm").open("wb") as f:
        f.write(f"PF\n{w} {h}\n-1.0\n".encode())
        arr.astype("<f4").tofile(f)
    subprocess.run([os.getenv("OIDN","oidnDenoise"),"-d","cpu","-f","RTLightmap",
                    "--threads","4","--hdr","source.pfm","-o","filtered.pfm"],cwd=cache,check=True)
    with (cache/"filtered.pfm").open("rb") as f:
        if f.readline().strip()!=b"PF" or list(map(int,f.readline().split())) != [w,h] or float(f.readline()) >= 0:
            raise ValueError("Expected little-endian RGB PFM")
        return np.fromfile(f,"<f4").reshape(h,w,3)


for path in sorted(cache.glob("*.npy")):
    image = np.load(path)
    rgb = image[:,:,:3]
    if path.stem=="Probes":
        # Average six cosine lobes and 4x4 samples per face. Low-pass at each
        # grid point, never across walls. Rows increase with height then depth.
        out = rgb.reshape(55,4,15,6,4,3).mean((1,3,4))
    else:
        nearest = distance_transform_edt(image[:,:,3] < .5,return_distances=False,return_indices=True)
        filtered = denoise(rgb[tuple(nearest)])
        out = filtered[tuple(nearest)][::-1]
    if not np.isfinite(out).all() or out.max() <= 0:
        raise ValueError(path)
    OpenEXR.File({},{"RGB":np.ascontiguousarray(np.maximum(out,0),dtype=np.float16)}).write(str(dest/(path.stem+".exr")))
    print(path.stem, out.shape, np.round(out.mean((0,1)),5),flush=True)
