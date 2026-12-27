"""Render the navigable relief layer from the same samples as Terrain3D."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
WORLD = ROOT / "src/world"


def terrain(x,z,field=None):
    if field is None:
        field = np.fromfile(WORLD / "beds.bin", "<f4").reshape(2048,1024)
    u, v = (x+4800)/8, (z+7680)/8
    a, b = u.astype(int), v.astype(int)
    u, v = u % 1, v % 1
    return np.where(
        u+v <= 1, field[b,a]*(1-u-v)+field[b,a+1]*u+field[b+1,a]*v,
        field[b+1,a+1]*(u+v-1)+field[b,a+1]*(1-v)+field[b+1,a]*(1-u))


def relief(width=625,height=1824,field=None):
    # Use the Texas map's playable bounds including the southern apron.
    z,x = np.mgrid[-6830:7759:complex(0,height),-3460:1540:complex(0,width)].astype('f')
    y = terrain(x,z,field)
    step = 5000/width
    grad_z,grad_x = np.gradient(gaussian_filter(y, .65),step)
    # Low, oblique northwest light, with a second scale to bring out the
    # skyline and the higher-frequency bedding between the contours.
    altitude = np.array([-75,-35,-20,0,28,53,90,129,180])
    paint = ['273c40','485654','6a715e','918762','b58d5c','c38254','b56942','d89f68','f1d8a6']
    rgb = np.array([list(bytes.fromhex(c)) for c in paint])
    color = np.stack([np.interp(y,altitude,channel) for channel in rgb.T],axis=2)
    shade = (0.68+grad_x*.81+grad_z*.67)/np.sqrt(1+grad_x**2+grad_z**2)
    convex = np.tanh((y-gaussian_filter(y,64/step))*.08)
    k = np.clip(.87+.7*(shade-.52)+convex*.20,.32,1.45)
    contour = np.exp(-(np.sin(np.pi*y/20)/.14)**2)
    k *= 1.-contour*np.clip(np.hypot(grad_x,grad_z)*2.,.0,.16)
    img = np.clip(color*k[:,:,None],0,255).astype('uint8')
    if field is None:
        wet = (abs(x+711.)<116.) & (abs(z-5305.)<50.) & (y<24.5)
        wet &= (abs(x+707.)>16) | (z<5326)
        img[wet] = [32,130,125]
    return Image.fromarray(img)


if __name__ == "__main__":
    relief().save(WORLD / "corridor_relief.png",optimize=True)
