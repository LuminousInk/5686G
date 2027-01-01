# Wattz company town

The fictional Taylor district uses the [city’s industrial edge between US 79 and FM 973](https://www.taylortx.gov/1276/Samsung-Austin-Semiconductor) and the block, alley and rail patterns in [Envision Taylor, pp. 110–121](https://www.taylortx.gov/DocumentCenter/View/14483/Envision-Taylor-Comprehensive-Plan#page=110). The [historic walking tour](https://taylormadetexas.com/about/architectural-walking-tour/) links the rail depot on East First with the storefronts on North Main. Here, leave the rail cut at the shift gate and follow the employee shuttle loop south to the store. A stranded cart and a till mark the company store. Shift Street faces the burned row across from one surviving family cottage. The alley leads to the Blackland drive. Two former bunk houses face the gate road. The foremen lived above the cut, up a footpath between the rails and the factory.

## Run

Use Godot 4.6.3 with a previously imported project. From the repository root, choose the public checkout or an existing isolated, authorized owner project. The five runtime scripts are under [src/world/taylor](../../../src/world/taylor). The alternate launcher uses the configured starting scene and connects to each corridor when it becomes ready. It changes no project setting or shared scene. The default launcher remains unchanged.

```sh
PROJECT="$PWD/src"
KIT="$PWD/tools/asset-pipeline/taylor"
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --fixed-fps 60 --path "$PROJECT" --script "$KIT/check.gd"
godot --headless --fixed-fps 60 --path "$PROJECT" --script "$KIT/check.gd" -- drive
godot --path "$PROJECT" --script "$KIT/play.gd"
```

The focused test takes the desk’s Capitol trip and places the player once on the gate road. It walks to all ten front paths and the store queue, checks 270 pavement heights across the approaches, then verifies grade, truck fit, sector unload and re-entry. Keep the original sibling `forecourts/models.json` with the test kit. The fixture control checks all seven selections against that file. The second run boards the stock truck, drives south from the gate, turns west through the shift rows, checks for impacts and gets out. In a source-only checkout the test briefly builds the authored road surfaces for inspection. No replacement house, store or collision is generated. The game holds the extension when the housing sources are absent.

The shared integrator can attach the runtime with this call in `src/world/corridor.gd` inside `_ready()`, after the Eden binding. The same listener is safe to bind twice. It uses the existing Wattz sector queue and unloads with that sector.

```gdscript
preload("res://world/taylor/company_town.gd").bind_site(self)
```

## Owner review

Run the check with `-- owner` after the script path to require the original models and the three existing Taylor sites. For eight private views use a graphical run with `-- views`. The check saves them under a new `user://taylor-review-*` folder only after all sites and models pass inspection. Use the approved, bottom-centred architectural selections at `res://archive/suburbs/standing_cabin.glb` and `res://archive/suburbs/ruined_shell.glb`. Both have separate derived SHA-256 pins and import-cache checks. The shell has one surface with a dusty replacement finish. The cabin retains its twelve textured materials. Door poses assume +Z frontage. Whole source packs are unsuitable. The plat reserves the original metric envelope while the loader checks each selection's native dimensions and triangles, retaining the exact openings in collision. Optional fixtures use the [forecourts](../forecourts/README.md) receipt and member checks.

Seven empty-ruin and three cabin assignments describe the intended mix. The upper-cover test is a geometry diagnostic. Confirm loss, materials, entrance orientation and contact in a private visual pass before accepting the composition. Keep all source art, import data and captures private.
