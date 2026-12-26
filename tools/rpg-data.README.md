# Ashfall: Lone Star — private RPG data lane
Isolated draft only; no repository checkout, PR, or engine changes. Fictional balance, inventory, grid-buildable defense/utility, Roundhouse encounters and versioned save contract. Not an implementation of gameplay, real-world weapon specifications, weapon targeting, or hardware. No binary content.
Schema dialect: JSON Schema Draft 2020-12, jsonschema 4.26.0 available at staging. Catalog docs strict additionalProperties=false, ID patterns/ranges and version const; standalone reference validator enforces IDs/references, quantities, loot probability weights (100), contiguous wave numbering and save stack/grid invariants.
Roundhouse grid cells are abstract 64x64 fixture coordinates; exact base grid/API and item identifiers not retrieved. No assumptions of engine integration. Power, defense and cooldown are arbitrary game-balance units only, not physical mechanics. Loot draw semantics: independent weighted table rolls with integer quantities within inclusive bounds (draft only). Existing base owns gameplay and save migration; do not claim compatible until review.
Canonical catalogs: content/items/weapons.json, content/items/consumables_loot.json (items and loot_tables in one document), content/buildings/settlement_pieces.json (buildings array), content/enemies/enemies.json, content/enemies/roundhouse_waves.json. Six strict schema files including save_state.v1.schema.json; no duplicate catalog files.
Commands from exact repository root:
  python tools/validate_rpg_data.py
  python tools/validate_rpg_data.py --save tools/tests/rpg_data/save_state.example.json
  python tools/test_rpg_data.py
  python -m json.tool content/items/weapons.json >/dev/null
  python tools/validate.py  # requires root's generic exact-file schema opt-in dispatch.
Integration: exact 493f4a8 foundation uses zone-only dispatch; root owns the generic exact-file opt-in adapter. Five mirrored schema files are byte-identical to canonical named schema files. Keep the existing Roundhouse check. Standalone RPG validator provides cross-file references and save validation. No gameplay/save migration integration is claimed. Preserve all fenced engine/core/render/gameplay/baker/roundhouse-zone paths. Run existing actual validator, public tests, and diff. No code or branch merge before root review.
