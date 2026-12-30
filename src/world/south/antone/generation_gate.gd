extends RefCounted

# Source generations are never interchangeable. This probe does not mount a
# resource pack, modify a scene, or claim a route passed.
const FALLBACK := "public_fallback"
const V1 := "canonical_v1"
const V2 := "lavaca_v2"
const V2_REVIEW := "lavaca_v2_distinct_models_review"
const ARCHIVES := {
 V1: {"sha":"0be3c6cd50e375c795b72670b77bdb16986d021024a6581e41eaa54ef9508c15", "bytes":222551185, "sources":36, "models":261, "layers":401},
 V2: {"sha":"ed306468956c8ba369f960d1ad5e200b2afc548080406647fabccaa83884d9ee", "bytes":248846949, "sources":47, "models":323, "layers":462},
}
const COMPANIONS := {
 "LoneStarCities.pck":"a7b3ae753eb64253d8e02fe5ee49a51a73f9cc46375a077d14fedfe6e9c0f065",
 "LoneStarPeople.pck":"5a858d5432396a8aeede5e36418591047cc34ecc841dc82768a7f9f3bb2e725d",
 "LoneStarModels.pck":"4dda72d8095c60f0b5d5f0c2a12bfa695ca69d43ae4b99d06ed8eae68e13ab3a",
}

static func inspect_archive(path: String, generation: String) -> Dictionary:
 if not ARCHIVES.has(generation):
  return {"generation":generation,"status":"unknown_generation","verified":false}
 var row: Dictionary = ARCHIVES[generation]
 if path.is_empty() or not FileAccess.file_exists(path):
  return {"generation":generation,"status":"absent","verified":false}
 var file := FileAccess.open(path,FileAccess.READ)
 if file == null:
  return {"generation":generation,"status":"unreadable","verified":false}
 var size := file.get_length()
 file.close()
 if size != row.bytes or FileAccess.get_sha256(path) != row.sha:
  return {"generation":generation,"status":"identity_mismatch","verified":false,"bytes":size}
 var zip := ZIPReader.new()
 if zip.open(path) != OK:
  return {"generation":generation,"status":"zip_unreadable","verified":false}
 var book: Variant = JSON.parse_string(zip.read_file("book.json").get_string_from_utf8())
 var entry_count := zip.get_files().size()
 zip.close()
 if not book is Dictionary or book.get("version") != 3:
  return {"generation":generation,"status":"wrong_book","verified":false}
 var sources: Variant = book.get("sources")
 var models: Variant = book.get("models")
 if not sources is Dictionary or not models is Dictionary or sources.size() != row.sources or models.size() != row.models or book.get("layers") != row.layers:
  return {"generation":generation,"status":"wrong_book","verified":false}
 return {"generation":generation,"status":"verified","verified":true,"bytes":size,"source_count":sources.size(),"model_count":models.size(),"layers":book.layers,"entries":entry_count,"sha256":row.sha}

static func inspect_companions(folder: String) -> Dictionary:
 var result := {}
 for name: String in COMPANIONS:
  var path := folder.path_join(name) if not folder.is_empty() else ""
  var exists: bool = not path.is_empty() and FileAccess.file_exists(path)
  var verified: bool = exists and FileAccess.get_sha256(path) == COMPANIONS[name]
  result[name] = {"present":exists,"verified":verified,"status":"verified" if verified else ("identity_mismatch" if exists else "absent")}
 return result

# The truth table is explicit and independent of file access. In actual use,
# supply only booleans from the exact inspectors and runtime version receipt.
# V1's historical Cities requirement is preserved; its People and Models
# remain independently optional (without them those original layers are absent).
# For the full new V2 authored scene all three companion identities and the
# actual versioned scene-source runtime receipt must be present.
static func choose(legacy: bool,lavaca: bool,cities: bool,people: bool,models: bool,v2_runtime_receipt: bool) -> String:
 if lavaca and cities and people and models and v2_runtime_receipt:
  return V2
 if legacy and cities:
  return V1
 return FALLBACK

static func inspect(legacy_path: String,lavaca_path: String,companion_folder: String,v2_runtime_receipt: bool = false) -> Dictionary:
 var legacy := inspect_archive(legacy_path,V1)
 var lavaca := inspect_archive(lavaca_path,V2)
 var companions := inspect_companions(companion_folder)
 var selected := choose(legacy.verified,lavaca.verified,companions["LoneStarCities.pck"].verified,companions["LoneStarPeople.pck"].verified,companions["LoneStarModels.pck"].verified,v2_runtime_receipt)
 return {"legacy":legacy,"lavaca":lavaca,"companions":companions,"v2_runtime_receipt":v2_runtime_receipt,"selected":selected,"resource_pack_mounted":false,"native_route_verified":false}
