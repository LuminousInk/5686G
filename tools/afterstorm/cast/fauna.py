"""Generate the depot wildlife. Run with python fauna.py OUT [stalker tyrant ...]."""
from pathlib import Path
import sys

from stock import stock
from gait import Step, RHYTHM


def make(name, folder):
    if name in ["skitter","dragoon"]:
        from vermin import arthropod
        animal = arthropod(name)
    else:
        animal = stock(name)
    animal.skeleton()
    glb = animal.package(name,animal,size=96)
    death = "die2" if name=="tyrant" else "die"
    for action in ["idle","run","attack","attack2","stagger","pain1",death]:
        Step(animal,action).attach(glb)
    if name=="dragoon":
        Step(animal,"draw").attach(glb)
    out = folder/(name+".glb")
    glb.save(out)
    profile = out.with_suffix(".glb.import")
    if not profile.exists():
        profile.write_text('[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[params]\n\n'
                           'meshes/light_baking=0\nmeshes/generate_lods=true\n'
                           'skins/use_named_skins=true\nanimation/import=true\n'
                           'animation/fps=48\ngltf/embedded_image_handling=3\n')
    print(name,len(animal.bones),"bones",len(animal.indices)//3,"triangles",out.stat().st_size//1024,"KiB",flush=True)


if __name__=="__main__":
    directory = Path(sys.argv[1])
    directory.mkdir(parents=True,exist_ok=True)
    for k in sys.argv[2:] or RHYTHM:
        make(k,directory)
