extends RefCounted

# Generation selection is a separate layer from the original V1 producer.
# Keep the public fallback and existing V1 owner installation unchanged.
const Gate = preload("res://world/south/antone/generation_gate.gd")
const LegacyDepot = preload("res://world/south/antone/depot.gd")
const LegacyGrade = preload("res://world/south/antone/grade.gd")
const LegacyPublisher = preload("res://world/south/antone/publisher.gd")
const VERSIONED := "res://world/south/antone/v2/"
const ReviewGate = preload("res://world/south/antone/v2/review_gate.gd")

# Do not activate V2 until the independently reviewed, versioned runtime
# modules, exact source receipt and all three original companions are present.
# This candidate intentionally has no V2 runtime-source receipt.
static func v2_source_receipt() -> bool:
 return false

static func v2_review_source_receipt() -> bool:
 return ReviewGate.requested() and ReviewGate.source_ready()

static func v2_expected_generation() -> String:
 return Gate.V2_REVIEW if ReviewGate.requested() else Gate.V2

static func uses_v2(generation: String) -> bool:
 return generation in [Gate.V2,Gate.V2_REVIEW]

static func folder() -> String:
 var path := OS.get_environment("LONESTAR_MODELS")
 if path.is_empty() and not OS.has_feature("editor"):
  path = OS.get_executable_path().get_base_dir()
 return path

static func select(austin_ready: bool) -> String:
 if not austin_ready:
  return Gate.FALLBACK
 # Explicit private review never falls into the historical pack namespace.
 if ReviewGate.requested():
  if ReviewGate.inspect(folder()):
   var reviewed_depot = load(VERSIONED+"depot.gd")
   if reviewed_depot != null and reviewed_depot.ready():
    return Gate.V2_REVIEW
  push_warning("Lavaca distinct Models review did not verify; no V2 activation")
  return Gate.FALLBACK
 # The original V1 path stays exactly as before, including its optional
 # People/Models behavior and its existing loader/UID validation.
 if v2_source_receipt():
  var path := folder()
  var inspected := Gate.inspect(path.path_join("LoneStarSanAntonio.zip"),path.path_join("LoneStarSanAntonio-v2-verified.zip"),path,true)
  if inspected.selected == Gate.V2:
   var depot = load(VERSIONED+"depot.gd")
   # The independently reviewed V2 depot must mount its own exact generation.
   if depot != null and depot.ready():
    return Gate.V2
 return Gate.V1 if LegacyDepot.ready() else Gate.FALLBACK

static func grade_for(generation: String):
 if uses_v2(generation):
  return load(VERSIONED+"grade.gd")
 return LegacyGrade

static func publisher_for(generation: String):
 if uses_v2(generation):
  return load(VERSIONED+"publisher.gd").new()
 return LegacyPublisher.new()
