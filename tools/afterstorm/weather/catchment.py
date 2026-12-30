"""Bake roof-independent collision heights for rain and wind-blown litter.

Run beside volume.py with trimesh, embreex, NumPy and Pillow installed.
The sun deck handles pitched roofs, the wall slots and open skylights separately.
No need to rebuild unless architecture or its in-world transforms change.
"""
import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image
import trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector

ROOT = Path(__file__).resolve().parents[3]
CELLS = 1024
SIDE = 112.0
EXCLUDE = {'Yucca', 'Trusses', 'Bluffs'}


def assemble():
    library = trimesh.load_scene(ROOT / 'src/architecture/depot.glb',process=False)
    scene = json.loads((ROOT / 'content/zones/roundhouse_greybox.json').read_text())
    objects = []
    for part in scene['architecture'].values():
        if part['mesh'] in EXCLUDE:
            continue
        yaw = np.deg2rad(part.get('yaw',0.))
        pose = trimesh.transformations.rotation_matrix(yaw,[0,1,0])
        pose[:3,3] = part['position']
        for name in library.graph.nodes_geometry:
            if name.split('_')[0] == part['mesh']:
                local, geom = library.graph.get(name)
                surface = library.geometry[geom]
                objects.append(surface.copy().apply_transform(pose @ local))
    return trimesh.util.concatenate(objects)


def main(folder):
    geom = assemble()
    scene = RayMeshIntersector(geom)
    height = np.zeros((CELLS,CELLS), np.float64)
    for z in range(0,CELLS,32):
        v,u = np.mgrid[z:z+32,0:CELLS]
        points = (np.stack([u.ravel(),np.zeros(u.size),v.ravel()],1)+.5) * SIDE / CELLS - SIDE*.5
        points[:,1] = 15.0
        rays = np.broadcast_to([0.,-1.,0.], points.shape)
        hits,ids,_ = scene.intersects_location(points,rays,multiple_hits=False)
        height[v.ravel()[ids],u.ravel()[ids]] = hits[:,1]
    # Fixed point avoids the +/-2 cm banding an R8 field would introduce.
    level = np.rint(4096*np.clip(height+1,0,15.99)).astype('uint16')
    result = np.stack([level>>8,level&255,np.zeros_like(level)],2)
    height_map = folder/'catchment.png'
    Image.fromarray(result.astype('uint8')).save(height_map)
    print('Centre levels:',float(height.min()),float(height.max()),'m')
    print('Grade',float(np.count_nonzero(level==4096))/level.size)
    params = height_map.with_suffix('.png.import')
    if not params.exists():
        params.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
                          '[params]\n\ncompress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=0\n')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory',type=Path,default=ROOT / 'src/afterstorm/weather',nargs='?')
    main(parser.parse_args().directory)
