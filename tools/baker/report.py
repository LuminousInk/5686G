"""Combine real Godot frame counters with a conservative 720p residency estimate."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import evidence

root = Path(sys.argv[1])
names = ["01_roundhouse_skylight_godrays", "02_roundhouse_doorway_exposure",
         "03_turntable_puddle_ssr", "04_shed9_west_yard"]
labels = ["01   BAY FAN  /  LOCOMOTIVE", "02   ENGINE BAY  /  LIGHT PROBE",
          "03   TURNTABLE  /  REFLECTION", "04   WEST YARD  /  SHED 9"]
sheet = Image.new("RGB",(1960,2468),"#161714")
draw = ImageDraw.Draw(sheet)
title = ImageFont.truetype("DejaVuSans-Bold.ttf",31)
text = ImageFont.truetype("DejaVuSans-Bold.ttf",21)
draw.text((16,18),"FALLOUT: LONE STAR    /    ROUNDHOUSE",font=title,fill="#fff4da")
draw.text((1940,27),"OPEN YARD     •     1.65 m     /     1280 × 720",anchor="ra",font=text,fill="#d6c5a5")
metrics = {}
proxy = {}
deltas = {}
for row,name in enumerate(names):
    images = []
    y = 83+row*595
    for col,state in enumerate(("off","on")):
        key = f"{name}_gi_{state}"
        image = Image.open(root/(key+".png")).convert("RGB")
        if image.size != (1280,720):
            raise ValueError(key)
        images.append(image)
        if row == 1:
            # Bookmark 02, central chest patch, pixel bounds at 1280x720.
            patch = image.crop((628,348,652,372))
            proxy[state] = [round(c,2) for c in ImageStat.Stat(patch).mean]
        record = json.loads((root/(key+".json")).read_text())
        if min(record["draw_calls"],record["primitives"]) < 1:
            raise ValueError(f"Missing live draw counters: {record}")
        histogram = image.convert("L").histogram()
        record["white_fraction"] = round(sum(histogram[253:])/(1280*720),6)
        metrics[key] = record
        x = 16+col*968
        draw.text((x,y),labels[row],fill="#e6decd",font=text)
        draw.text((x+960,y),"GI   "+state.upper(),font=text,fill="#ffc270" if col else "#c0c1bc",anchor="ra")
        sheet.paste(image.resize((960,540),Image.Resampling.LANCZOS),(x,y+34))
    delta = sum(ImageStat.Stat(ImageChops.difference(*images)).mean)/3
    if delta < .05:
        raise ValueError(f"{name} shows no measurable GI change")
    deltas[name] = round(delta,3)
sheet.save(root/"gi_comparison_sheet.png")

def overhead(name):
    counters = json.loads((root/(name+".json")).read_text())
    with Image.open(root/(name+".png")) as plan:
        if plan.size != (1280,720):
            raise ValueError("Wrong resolution for "+name)
        counters["white_fraction"] = round(sum(plan.convert("L").histogram()[253:])/(1280*720),6)
    return counters


overview = overhead("yard_overview")
defense_map = overhead("defense_map")
extras = {name:overhead(name) for name in ("power_bay","i35_drive")}


def peak(name):
    return max(m[name] for m in [overview,defense_map,*extras.values(),*metrics.values()])

# Include the entire scene even when a subset of triangles is culled.
triangles = max(m["scene"]["triangles"] for m in [*metrics.values(),*extras.values()])
mib = 1024**2
# Budget all 17 authored maps as 1 byte/texel BC7 plus full mips.
resident = {
    "pbr_and_signs": 17*1024**2*4//3,
    "lightmaps_and_probes": (1536**2+5*1024**2+3*768**2+5*512**2+825)*12,
    "train_uncompressed_with_mips": (2*2048**2+7*1024**2)*4*4//3,
    "mesh_vertices_indices_and_shadow_meshes": triangles*3*112,
    "forward_plus_attachments_ssr_ao_history": 1280*720*224,
    "shadow_maps": (2048**2+4096**2)*4,
    "four_sdfgi_cascades": 4*128**3*64,
    "volumetric_history": 192*96*96*48,
    "sky_probes_and_misc": 128*mib,
    "terrain_height_control_color_and_mips": 4*256**2*24,
    "corridor_ground_and_rock_mips": 4*1024**2*4//3,
    "texas_relief_atlas": 625*1824*4,
    "sky3d_maps_and_streaming_reserve": 256*mib
}
reserve = 512*mib
working = max(peak("video_bytes"),sum(resident.values())) + reserve
gates = {"estimated_vram_bytes":6000000000,"draw_calls":2000,"visible_triangles":4500000}
observed = {"estimated_vram_bytes":working,"draw_calls":peak("draw_calls"),
            "visible_triangles":max(triangles,peak("primitives"))}
report = {
    "render_inputs_sha256":evidence.inputs(), "png_sha256":evidence.pngs(root),
    "proxy_chest_mean_rgb_8bit":proxy,
    "target":"Intel Arc A750 8 GB", "resolution":[1280,720],
    "hardware_tested":False, "limits":gates, "observed_or_upper_bound":observed,
    "estimated_vram_gb":round(working/1e9,3),
    "estimation":"Larger of peak reported allocation and asset/render buffer model plus driver reserve. Triangle upper bound uses larger of full mesh count and peak submitted primitives including extra passes.",
    "modeled_bytes":resident,"driver_reserve_bytes":reserve,
    "peak_reported_bytes":peak("video_bytes"),"full_mesh_triangles":triangles,
    "mean_absolute_rgb_delta_8bit":deltas,"overview":overview,"defense_map":defense_map,"frames":metrics,"extras":extras,
    "pass":all(observed[k]<=limit for k,limit in gates.items())
}
(root/"budget_report.json").write_text(json.dumps(report,indent=2)+"\n")
print("Budget gate",observed,report["pass"])
if not report["pass"]:
    sys.exit(1)
