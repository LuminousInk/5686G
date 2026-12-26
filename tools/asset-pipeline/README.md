# Ashfall / Fallout: Lone Star asset pipeline - isolated draft

## Scope and integration gate
This tools-only lane is staged against the verified Roundhouse foundation commit `493f4a87133ff95d286ec2c4a47dfb47f3f9fbf9`. No runtime/gameplay/source changes or imported production assets. The lane is a tooling pipeline, not an asset/style approval or deployment.

## Usage
From the verified project root, after reviewing the isolated scripts:
- `python tools/asset-pipeline/fetch_polyhaven.py --repo REAL_REPO_URL` emits a JSON shortlist and explicit unmatched categories. No texture/HDRI download by default. Exact category constraints intentionally produce an empty list rather than substitute unproven "caliche" or "oil stained" lookalikes. The shortlist uses provider descriptive metadata, not visual confirmation. Review authors and source pages and select exact IDs.
- `python tools/asset-pipeline/fetch_polyhaven.py --repo REAL_REPO_URL --resolution 2k --download VERIFIED_ID --budget-mib 64` downloads explicitly selected shortlisted IDs only. Diffuse/NormalGL/Rough required, optional AO, displacement/metal when exposed. Downloaded HDRIs use Radiance HDR. Max map dimension is 2048, default 1024. Mixed lower variants are reported; no resizing, arbitrary texture synthesis, models, executable donor assets, signup, payment, or API key. Actual provider size+MD5, local SHA256, and image dimensions recorded. Cache is `.polyhaven-cache/` with local ignore `*` (not a global ignore mutation). Install existing Pillow if needed for JPEG, otherwise JPEG verification fails closed.
- `node tools/asset-pipeline/lint_glb.mjs ASSET.glb --profile character`: default Arc A750 draft budgets prop 25k, environment 75k, character 60k, hero 120k triangles per scene instance; adjustable with `--max-triangles`. These are provisional project policy, not measured GPU performance. Uses official glTF Transform core and extensions, no network at runtime. Install locked dependencies with `npm ci --prefix tools/asset-pipeline --ignore-scripts`; exact core/extensions 4.5.1 are pinned. Reject unresolved compressed/instanced assets, external URIs, unsupported primitives, malformed input, >2K textures, missing texture size, untextured material .5 roughness, feet/base geometry outside tolerance, explicit |z_offset| >.02 m. glTF native Y-up default, Z-up configurable for preconverted assets; z_offset checks explicit metadata only and missing value warns; downstream scene placement separate. AABB is static source mesh + node transforms, not skinned/morph pose envelope or complete glTF schema validator. Unknown uniform texture pixel values are not decoded; scalar .5 is detected when no MR texture. Instance triangle and unique triangle stats both provided. Exit 0 pass, 1 policy fail, 2 parse/IO/dependency unsupported. Manual visual check still required.
- `python tools/asset-pipeline/catalog_local_assets.py /real/local/model/root` emits inventory JSON stdout with stable relative path, size, SHA256, duplicate groups, and unknown license/import eligibility. No model parsing/import/execution; no symlink traversal. `--no-hash` metadata-only for large libraries; `--max-files` bounds count. Do not infer CC0 or approval for local extracted assets.

## Attribution / license
The provider's public documentation describes free public API access and CC0 assets, along with an app-identifying User-Agent and provider attribution when using the live API. See https://polyhaven.com/our-api, https://polyhaven.com/license, https://github.com/Poly-Haven/Public-API/blob/main/ToS.md. Attribution for project credits/asset-importer: "Materials and HDRIs: Poly Haven (https://polyhaven.com), CC0." Provider catalog metadata licensing verified, not a signed attestation. Every actual asset still requires exact metadata/bytes verification. This source-only task obtained no new texture/HDRI binary.

Primary dependency documentation: https://gltf-transform.dev/modules/core/classes/Node ; https://gltf-transform.dev/modules/core/classes/Texture ; https://gltf-transform.dev/modules/core/classes/Material ; https://gltf-transform.dev/extensions.

## Standalone validation
From the verified project root, run:
```sh
python -m py_compile tools/asset-pipeline/fetch_polyhaven.py tools/asset-pipeline/catalog_local_assets.py
python tools/validate.py
node --check tools/asset-pipeline/lint_glb.mjs
python tools/asset-pipeline/test_asset_pipeline.py
npm ci --prefix tools/asset-pipeline --ignore-scripts
npm test --prefix tools/asset-pipeline
```
The tests cover mocked provider metadata/digest/dimension checks, read-only catalog inventory, and GLB linter policy. The real CLI tests construct a tiny embedded GLB and exercise positive and negative parser paths in a temporary directory; no binary fixture enters Git. No live Poly Haven asset download or real production mesh import is implied. The engine's project-wide verification uses `bash tools/verify.sh` on Godot 4.6; a different version is not a substitute for the foundation target.

## JSON contracts
Fetcher `schema_version=1`: provider/license_url/api_terms/shortlist/downloads/unmatched; candidates have id/name/type/license/source_url/authors/metadata. Each downloaded map record includes url/size/md5/resolution/format/local_path/sha256/dimensions/bytes. Catalog `schema_version=1`: root/hashes/number_of_files/total_bytes/distinct_hashes/duplicates/files/errors. GLB success/fail report `schema_version=1`: path/pass/errors/warnings/triangles/uniqueTriangles/vertices/drawCalls/bounds/textureCount/textures/roughness/zOffsets/limits (no-default-scene error may omit stats). All three output JSON on stdout; errors stderr and nonzero status.
