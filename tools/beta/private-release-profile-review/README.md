# R7 private Android release profile: source / packaging handoff

This is a private Android release-profile overlay, not an owner/debug/vendor update. Baseline exact already-verified R7 final5 source (bay/trade/pickup/static layout/held visual), not arbitrary current owner HEAD. If needed, the separate final5 runtime patch from R6 has SHA256 c9758f6ff37596f434bc448821f4a7f59a6719b862f494c26136f46e04bf2790; do not apply private export profile to owner debug project.

## Source review artifacts

- `release-console-boundary-private.patch` SHA256 2b40b48d212080a812f672930b4beac9fca7e8777810d76be52c26318823fb24, exact three modified files plus new inert Node. Clean `git apply --check` against private final5 PASS. `release-profile-pins.json` SHA256 f12b26c9b765bc1ac91295d99a2835b32090256ca86a8da98ec34bb14b428d83 records before/after.
- Optional separate private version metadata patch `R7-private-version-metadata.patch` SHA256 fc758d2bb2441240d49a27242d812b60231a9afdae486842c51a0bdbd8d99dc1; only version/code6→7 and name0.1.5→0.1.6-friends-beta. Clean check against private release-profile source PASS; `version-pins.json` e2225f06da7fc71c092c012611f1b631bbd7050c565864a12223d9b2237a8a8b. No deployment instruction.
- Exact source proof witness `release-boundary-witness.gd` SHA256 5c7aecef3f11b81590b1741e0a93e5cb06cf8d6c3be8fa25b0c95a48e1e2562d.

The project retains the autoload name LimboConsole with a tiny inert Node whose only interface is is_open() always false; ordinary movement query remains unchanged. The private session no longer constructs the developer-registration child, the unused console input actions are removed, and private Android export filters exclude the vendor console resources plus developer script/UID. Debug owner's original console and vendor files are not changed or deleted. Existing application-specific routines are not exposed by an inert stub. Original vendor release option alone was insufficient for package reduction: original _init constructs GUI/theme before checking the release toggle. This is not a global modification of developer workflow.

## Actual native evidence

Godot 4.6.stable.official.89cea1439, separate private release source profile on the native headless debug executable, isolated HOME/XDG/disposable save.

| Check | Result | Actual log SHA256 |
|---|---|---|
| Inert autoload, no GUI/input/action/registration child, ordinary game spawn and teardown | 12/0 | d75beaf7251b0e21768e25eb7f448d4a8a854ae87ea907a544202af8634affae |
| Existing touch/death/Back | 53/0 | d1f1277539af05ed6c2f2151dec1959bd31feecf6f25471d3c78ac5ae47c8e09 |
| Existing explicit full Mobile policy | 168/0 | 9568d0c29f9320cc65806716cc3519adacc7dc4dbe35e493722d011470d18275 |
| Actual strict generated save | PASS | c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026 |

All 168 labels exactly prior R7 final5, both integrated logs clean; no developer-console test mismatch or modified existing tests. Save SHA256 2dbb3f6942f3d0daa07d2742005c4edaf3a4e639a58f62ee7faac8d6d4922a99. Source pins verified before/after. Existing explicit policy test patch is separate and was reversed to original test text in the private export copy (tests excluded anyway). No desktop test waivers: historical Mobile-runtime desktop expectation failures 160/5 and 163/5 retained.

## Actual package proof (no binaries or signing materials in handoff)

Delivered signed R7 SHA256 c4995bac8cc03697a3b5ea51b91a9e83ccbc30fdc9c95e0daac647c3bd38bbb7, 186,534,799 bytes. Delivered signed R6 SHA256 ed1a8fafc3f526f7b550374d8aeb726d433d0ecd6fcae0ffd8a05efae38c8307, 194,152,780 bytes. Actual signed apples-to-apples reduction **7,617,981 bytes (3.9237%)**. Same package com.luminousink.lonestar.beta, arm64, SDK min24/target35, versionCode7/name0.1.6-friends-beta, same verified signer identity; ordinary Android upgrade identity preserved structurally.

Source-only build used existing pinned Godot non-Gradle local release template/SDK, no new dependencies. Header and typed Vulkan/provider manifest correction reused exact previously verified script; exact prior template themed icon and 16 legal notices retained. Binary manifest signed gate PASS SHA256 5bd070bdfac36c04c8d067beb28599700a87c862ca27b7cc21d68b11d6da01bd. AAPT/AAPT2 clean, 16KB alignment PASS. All1514 signed payload members identical to aligned unsigned by content/size/method, CRC PASS, signed receipt SHA256 57730c7fc1cd224fe798833de49fdc277936d1e523ce3a2f73877e88994ecedd.

Exact raw R6→R7 package comparison removed 36 console-only entries (all five imported Monaspace fontdata total7,546,373 stored bytes), added two inert script/remap entries; exactly 10 expected retained metadata/runtime entries differ. Complete R6→R7 1502 exact common entries. Other assets, baked lighting textures, native libraries and resource table identical. Vendor console implementation, developer script, old theme and fonts absent, except two retained exact legal notice files. Raw dependency receipt SHA256 8d5d7183754b45d4882d95b53e6c0265e6115b5ae321052f616def7a61b3c684: all644 actual remap/import targets present, project.binary points to inert autoload, no console paths in project/class cache/export index. UID cache retains the same24 legacy path-name metadata occurrences as prior R6 (not active export index); no missing remap targets. Final aligned unsigned payload gate SHA256 2bdb8327243c1cdaf9d739787c5e40ea0ffaa7d540ad17a078b78a369024b824. These are structural dependency and package checks, not a physical-device startup proof.

Physical Android installation/upgrade, actual release-template runtime, phone-specific touch/appearance, audio and performance are still unverified. Keep owner/debug/vendor behavior unchanged; reconcile exact current owner source independently before considering a source review. No raw APK, keys, signing data, output download links or owner edits included.
