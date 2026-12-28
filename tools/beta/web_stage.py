"""Stage a Godot 4.6 single-thread Web export in an external directory."""
from argparse import ArgumentParser
from pathlib import Path
from zipfile import ZipFile
import json
import re
import shutil

REPO = Path(__file__).resolve().parents[2]
LIBS = {
    'limbo': 'addons/limboai/bin/liblimboai.web.template_release.wasm32.nothreads.wasm',
    'terrain': 'addons/terrain_3d/bin/libterrain.web.release.wasm32.nothreads.wasm',
}
SLOTS = (30, 33, 34, 37, 38, 44, 45, 46, 54, 59, 61, 63, 66, 68, 71, 72, 75, 76, 79, 80)
WEB = """
[preset.2]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.bin,*.txt,*.dialogue"
exclude_filter="*.psd,*.blend,addons/proton_scatter/presets/*,addons/phantom_camera/examples/*"
export_path=""
script_export_mode=2

[preset.2.options]
custom_template/release=""
variant/extensions_support=true
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
"""


def rewrite(path, rules):
    text = path.read_text()
    for old, new in rules:
        if old not in text:
            raise ValueError(f'Check the GL profile for {path.name}, missing {old[:48]!r}')
        text = text.replace(old, new)
    path.write_text(text)


def project(root):
    rewrite(root/'project.godot', [
        ('"Forward Plus"', '"GL Compatibility"'),
        ('="forward_plus"', '="gl_compatibility"'),
        ('run/main_scene="res://beta/start.tscn"', 'run/main_scene="res://main.tscn"'),
        ('anti_aliasing/quality/use_taa=true', 'anti_aliasing/quality/use_taa=false'),
        ('lights_and_shadows/directional_shadow/size=2048',
         'lights_and_shadows/directional_shadow/size=1024'),
        ('custom_user_dir_name="LoneStarPlaytest"', 'custom_user_dir_name="LoneStarWebPreview"'),
        ('[rendering]', '[rendering]\nrenderer/rendering_method.web="gl_compatibility"\n'
         'textures/vram_compression/import_etc2_astc=false\n'
         'textures/vram_compression/import_s3tc_bptc=true'),
    ])
    with (root/'export_presets.cfg').open('a') as out:
        out.write(WEB)


def display(root):
    # Keep the main project on Forward+. GL uses distance fog, vehicle dust
    # and the same sky with explicit colour conversion and ambient fill.
    for name in ['rendering/lighting.gd', 'world/garden.gd', 'world/corridor.gd']:
        path = root/name
        regex = r'(?m)^(\s*[\w.]+\.(?:ssao|ssr|ssil|sdfgi|volumetric_fog|auto_exposure)_enabled\s*=\s*).+$'
        path.write_text(re.sub(regex, r'\1false', path.read_text()))
    rewrite(root/'rendering/lighting.gd', [
        ('for point in zone.dust:', 'for point in []:'),
        ('\tvar drift := FogVolume.new()', '\tif RenderingServer.get_current_rendering_method()=="gl_compatibility":\n\t\treturn\n\tvar drift := FogVolume.new()')])
    rewrite(root/'world/biome_director.gd', [
        ('local_fog.material = FogMaterial.new()\n\tlocal_fog.material.edge_fade = .7', 'local_fog.hide()'),
        ('local_fog.material.albedo = haze', 'local_fog.hide()'),
        ('local_fog.material.density = .0058 if current=="metro" else .0018', ''),
        ('var density: float = CLIMATES[current][1]', 'var density: float = CLIMATES[current][1]*1.12')])
    rewrite(root/'world/corridor.gd', [
        ('sky.environment.ambient_light_energy = .30', '''sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
\t\tsky.environment.ambient_light_color = Color("c8d6eb")
\t\tsky.environment.ambient_light_energy = .665
\t\tsky.environment.ambient_light_sky_contribution = .18
\t\tsky.environment.adjustment_saturation = .876
\t\tsky.environment.adjustment_brightness = 1.035'''),
        ('sky.environment.adjustment_contrast = 1.165', 'sky.environment.adjustment_contrast = .991'),
        ('sky.environment.tonemap_exposure = .78', 'sky.environment.tonemap_exposure = 1.025'),
        ('sky.environment.fog_light_energy = .71', 'sky.environment.fog_light_energy = .88')])
    rewrite(root/'world/high_plains.gdshader', [
        ('COLOR = mix(vec3(.206,.139,.092),air,smoothstep(-.22,.001,d.y));', '''COLOR = mix(vec3(.206,.139,.092),air,smoothstep(-.22,.001,d.y));
\tCOLOR = pow(max(vec3(0.),COLOR),vec3(.488));''')])
    rewrite(root/'world/biome_director.gd', [('"metro":["52c06e",.0032]','"metro":["8aa58b",.00255]')])


def materials(root):
    for path in root.rglob('*.import'):
        name = path.relative_to(root).as_posix()
        if name.startswith('.godot/') or name.endswith('.glb.import'):
            continue
        text = path.read_text()
        if 'importer="texture"' not in text:
            continue
        if name.startswith(('world/cities/', 'world/sky/', 'world/texas.png.',
                            'world/corridor_relief.png.', 'world/catchment.png.')):
            continue
        limit = 512
        # Android WebGL generally lacks desktop S3TC compression. Some
        # add-ons include sample textures with a desktop-only import mode.
        if name.startswith('addons/'):
            if 'compress/mode=2' not in text:
                continue
            limit = 256
            text = text.replace('compress/mode=2', 'compress/mode=1')
        if name.startswith('texas_ruins/') and not any(x in name for x in ('capitol', '/city/', 'large-buildings')):
            limit = 256
        if name.startswith('lone_kit/') and int(name.split('/')[1]) not in (44, 46, 80):
            limit = 256
        # On phones the renderer still draws the same landscape and buildings.
        # Preserve height and lane fields. Lower the cost of static lightmaps.
        if name.startswith('rendering/baked/'):
            limit = 256
        if name.startswith('rendering/') and 'target' in name:
            limit = 128
        text = re.sub(r'process/size_limit=\d+', f'process/size_limit={limit}', text)
        if name.startswith(('archive/', 'lone_kit/', 'texas_people/', 'texas_ruins/', 'rendering/materials/')) and '.exr.' not in name:
            quality = 0.77 if name.startswith('lone_kit/') else 0.74
            text = re.sub(r'compress/mode=\d+', 'compress/mode=1', text)
            text = re.sub(r'compress/lossy_quality=[\d.]+', f'compress/lossy_quality={quality}', text)
        if name.startswith('world/materials/'):
            mode = 1 if name.endswith('_normal.webp.import') else 0
            text = re.sub(r'compress/mode=\d+', f'compress/mode={mode}', text)
            text = re.sub(r'compress/lossy_quality=[\d.]+', 'compress/lossy_quality=0.95', text)
        if text != path.read_text():
            path.write_text(text)


def scenery(args, root):
    if args.city:
        shutil.copytree(args.city, root/'texas_ruins',
                        ignore=shutil.ignore_patterns('.godot', 'pieces.json', 'root.tscn'))
    if args.people:
        target = root/'texas_people'
        for sub in ['models', 'fabric']:
            (target/sub).mkdir(parents=True)
            for file in (args.people/sub).iterdir():
                if file.name.endswith(('.glb', '.png', '.png.import')):
                    shutil.copy2(file, target/sub/file.name)
        shutil.copy2(args.people/'index.json', target/'index.json')
    if args.stock:
        target = root/'lone_kit'
        data = json.loads((args.stock/'index.json').read_text())
        data['models'] = {str(i): data['models'][str(i)] for i in SLOTS}
        data['textures'] = {k: v for k, v in data['textures'].items() if int(v.split('/')[0]) in SLOTS}
        for slot in SLOTS:
            entry = f'{slot:02d}'
            shutil.copytree(args.stock/entry, target/entry)
        (target/'index.json').write_text(json.dumps(data))


def stage(args):
    root = args.output.resolve()
    if root.is_relative_to(REPO) or root.exists():
        raise ValueError('Choose a new directory outside the source checkout')
    ignore = shutil.ignore_patterns('.godot', 'tests', '*.tmp', 'private', 'LoneStar-Sources',
                                    '*.pck', 'Lone-Star-81-Downloaded-Asset-Index.json')
    shutil.copytree(REPO/'src', root, ignore=ignore)
    shutil.copytree(REPO/'content', root/'content', dirs_exist_ok=True)
    for key, name in LIBS.items():
        with ZipFile(getattr(args, key)) as archive:
            (root/name).write_bytes(archive.read(name))
    project(root)
    display(root)
    scenery(args, root)
    materials(root)
    print(f'Ready for import at {root}')


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('output', type=Path)
    for key in LIBS:
        cli.add_argument('--'+key, required=True, type=Path, help='Godot extension ZIP')
    for key in ('city', 'people', 'stock'):
        cli.add_argument('--'+key, type=Path, help='Optional cooked scenery directory')
    stage(cli.parse_args())
