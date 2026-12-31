# Wattz company town

The fictional Taylor district uses the [city’s industrial edge between US 79 and FM 973](https://www.taylortx.gov/1276/Samsung-Austin-Semiconductor) and the block, alley and rail patterns in [Envision Taylor, pp. 110–121](https://www.taylortx.gov/DocumentCenter/View/14483/Envision-Taylor-Comprehensive-Plan#page=110). The [historic walking tour](https://taylormadetexas.com/about/architectural-walking-tour/) links the rail depot on East First with the storefronts on North Main. Here, leave the rail cut at the shift gate and follow the employee shuttle loop south to the store. A stranded cart and a till mark the company store. Shift Street faces the burned row across from one surviving family cottage. The alley leads to the Blackland drive. Two former bunk houses face the gate road. The foremen lived above the cut, up a footpath between the rails and the factory.

## Run

Use Godot 4.6.3 with a previously imported project. From the repository root, choose the public checkout or an existing isolated, authorized owner project. Keep the source scripts together with their sibling `forecourts` directory. The alternate launcher uses the configured starting scene and connects to each corridor when it becomes ready. It changes no project setting or shared scene. The default launcher remains unchanged.

```sh
PROJECT="$PWD/src"
KIT="$PWD/tools/asset-pipeline/taylor"
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --fixed-fps 60 --path "$PROJECT" --script "$KIT/check.gd"
godot --headless --fixed-fps 60 --path "$PROJECT" --script "$KIT/check.gd" -- drive
godot --path "$PROJECT" --script "$KIT/play.gd"
```

The focused test takes the desk’s Capitol trip and places the player once on the gate road. It walks the block and checks truck fit, grade, sector unload and re-entry. The second run boards the stock truck, drives south from the gate, turns west through the shift rows, checks for impacts and gets out. In a source-only checkout the test briefly builds the authored road surfaces for inspection. No replacement house, store or collision is generated. The game holds the extension when the housing sources are absent.

## Owner review

Run the check with `-- owner` after the script path to require original models. Use only approved, bottom-centred, +Z-facing architectural selections imported through the existing `res://assets/archive/<LS-tag>.glb` reference paths. Whole source packs are unsuitable. The plat reserves the original metric envelope while the loader checks each selection's native dimensions and triangles, retaining the exact openings in collision. Optional fixtures use the [forecourts](../forecourts/README.md) receipt and member checks.

Seven empty-ruin and three cabin assignments describe the intended mix. The upper-cover test is a geometry diagnostic. Confirm loss, materials, entrance orientation and contact in a private visual pass before accepting the composition. Keep all source art, import data and captures private.
