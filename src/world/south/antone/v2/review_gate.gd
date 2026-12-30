extends RefCounted
const Gate = preload("res://world/south/antone/generation_gate.gd")
const OriginalKit = preload("res://world/south/stock.gd")
const ReviewKit = preload("res://world/south/antone/v2/review_models_stock.gd")
const FLAG := "LONESTAR_SOUTH_LAVACA_V2_REVIEW"
const MODEL_PATH := "LONESTAR_SOUTH_LAVACA_V2_MODELS_PCK"
const MODEL_SHA := "ab3a872f5a0f2a76b5bc8f4e4ad9f57f5df292cb61c3e71565eb8bc0afc8e26d"
const MODEL_BYTES := 275690088
const SOURCE_PINS := {
	"tests/antone_walk_v2.gd":"95e8f7de84d3da8f9749bd4f20ab3aa03c71c9eba9e08d41157d4f130f60d00c",
	"tests/flores_drive_v2.gd":"89f3830e6dfb1fd324af9748c43541efeb11f79e4a243bc310fd8f46330080df",
	"tests/san_antonio_v2.gd":"ff2f4ae869dd5458f5a81fd493a08f388bd268355d40808c2e49b69bfd245603",
	"world/corridor_streamer.gd":"eaf4707db787669bab55f247adfc87f18579f10565ab05a6eb6cb1023a82fa3c",
	"world/south/antone/backsteps.gd":"23a88c79821080920a4f48f857cfbef4f7eb6d5617a9f9f97efe9ed879cc1bdf",
	"world/south/antone/blocks.gd":"45e9210265b8aeedfb2e257de051728a82d8351acaa125bc34b1f780edcd0d3e",
	"world/south/antone/breaks.gd":"6359caac518fc0c93db2030e36f317f319b042dc0e07f2020df905ddfbd86b66",
	"world/south/antone/dispatch.gd":"5841015b720dc61df71983855e95aef3dfbd7ec735bd0ca4f4432c5d46fe53cd",
	"world/south/antone/freeways.gd":"328059637002741ca7dce94e9d84d4c742d619ad0049e1a427d57595d72f64b1",
	"world/south/antone/generation_gate.gd":"9dddd4dda897d5e501466950a4d18d3b549359db3a00b4bd5ec85d9b02905cac",
	"world/south/antone/leona.gd":"896a2b701b0988172f491063c152bf610da2277109e42111887e027ade4a44a7",
	"world/south/antone/riverfront.gd":"0e09addbfc9edb1a70192d6d7b8ff2a042b92bf47a93b1a195f42f02edcd1b06",
	"world/south/antone/stock.gdshader":"a7f524dd1fd1b551c4258725d875519b4b353431f75992aba27ab6b85581c3c6",
	"world/south/antone/surfaces.gd":"afbf075a446aae50b2b982e47c0257f9bb2b4bfead4f039ce8eec5897cd315bf",
	"world/south/antone/v2/counters.gd":"e0d562b77eee0374c9a34c2e91adcb4ede1978466080c9162854ea1dad537d01",
	"world/south/antone/v2/depot.gd":"564c9fe2978c7e136c8c93dcb3116c2393d988c1a0d0b0af7c5a7a17f9cc50d4",
	"world/south/antone/v2/downtown.gd":"ac0959569dfd61c4e3917739c0eb52536b29f6a2f583ba9ac3bce0bf8b699e9a",
	"world/south/antone/v2/flores.gd":"af596602b714f729985ddc31b57a27034f8572670b799c170d05c2d649761464",
	"world/south/antone/v2/grade.gd":"b6a50205bb8b383d62e088caa9e226296c068b8476fb5cbdd4a1f4e66c97f625",
	"world/south/antone/v2/imports.gd":"5eab9ec5884d4d8e7f0674e25f9da6583637d47d013643907365e87369c5fc6d",
	"world/south/antone/v2/landing.gd":"5baab28be1d28d3baf516cfd655599b586cdbaff5641d8d01d1d830f9316114b",
	"world/south/antone/v2/lavaca.gd":"1475215a545c348a8a9382caf6677f5101e831ee2c1f1ed5115b85edfc336038",
	"world/south/antone/v2/neighbours.gd":"1326d72564a7f5e40c9664d264548486925237e0f2c03f92f6db3cca1d59c0c8",
	"world/south/antone/v2/pavements.gd":"d970d8a18041c9e5e04d0dbbcfb6b3cdf76aca2a42c02a63fb89f23ff45f8d78",
	"world/south/antone/v2/publisher.gd":"f5f0ec5a6b8eb6ccff48b7e3eaf31f294e9ae7817c0b14b9c1652923962ef572",
	"world/south/antone/v2/regular.gd":"902ecc72fb7b3274fb2e9cb4f397983daa9cddb14e76fe522ebbf0273df18a12",
	"world/south/antone/v2/review_models_exact_roles.json":"41bf15145e3f368ca9bee89c71ed72cc16c9d44adc2f0888b35fd6ebb12cb509",
	"world/south/antone/v2/review_models_stock.gd":"7c414e41e4b7c9376359425ef0cbd4f9feac250dab469ca1e44dc5612eba0dd0",
	"world/south/antone/v2/rose.gd":"f5e05c893dd23a0a156d654c98235bc13a7a9c1adad72e1e7362e4f6651cfbee",
	"world/south/antone/v2/shops.gd":"d9095220fca3f9a48e455fe9274484d78ca95c396ecf6a723482902124ded468",
	"world/south/antone/v2/skyline.gd":"86fb65c12e6599575712e37bf99d6ab194be553b83277e45b5c91f2114b0fa96",
	"world/south/antone/v2/stations.gd":"974fec1e09145f00b927de9b52730313bf54925c88526cfc9d6335090191da9f",
	"world/south/antone/v2/stockyards.gd":"c2ac9ff8d5aeefc41848a57bb106e37c3e01783f8bd932fdde4abe39a7997e44",
	"world/south/antone/v2/streets.gd":"fd5b15c185e91cad03f2df6962f0f5fc313770454495a2f65b670df176fd291e",
	"world/south/antone/v2/ward.gd":"b841aee6a152252e8e639a231b7fd0f3e50fac33564b7ca5ec64277f43b9b4ac",
	"world/south/antone/v2/water_street.gd":"bced55d3b73f3de32ef5b7461ffa5b50aebdc88e33a749433ecfc0ee12368ab2",
	"world/south/antone/v2/weather.gd":"03aef085823fa3e521ed4b9db5d0de114ba67f37d0c0bfafbaa19d2b8eb63ef8",
}
static var checked := false
static var passed := false
static var checked_folder := ""

static func requested() -> bool:
	return OS.get_environment(FLAG)=="1"

static func kit():
	return ReviewKit if requested() else OriginalKit

static func source_ready() -> bool:
	# Source checkout only; no export or automatic production activation.
	if not requested() or not OS.has_feature("editor"):
		return false
	for path: String in SOURCE_PINS:
		var file := "res://"+path
		if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=SOURCE_PINS[path]:
			return false
	return true

static func inspect(folder: String) -> bool:
	if checked:
		return passed and checked_folder==folder
	checked=true
	checked_folder=folder
	if not source_ready() or folder.is_empty() or not folder.is_absolute_path():
		return false
	for flag: String in ["LONESTAR_SOUTH_REVIEW_PEOPLE_SIX","LONESTAR_SOUTH_REVIEW_FREIGHT_HARDWARE_RAILHEAD","LONESTAR_SOUTH_REVIEW_BLACKLAND_DISPATCH","LONESTAR_SOUTH_ORIGINAL_V1_MODELS_REVIEW"]:
		if OS.get_environment(flag)=="1":
			return false
	if FileAccess.file_exists(folder.path_join("LoneStarModels.pck")):
		return false # Never mount both distinct/historical model namespaces.
	var status := Gate.inspect_archive(folder.path_join("LoneStarSanAntonio-v2-verified.zip"),Gate.V2)
	if not status.verified:
		return false
	var companions := Gate.inspect_companions(folder)
	if not companions["LoneStarCities.pck"].verified or not companions["LoneStarPeople.pck"].verified:
		return false
	var model_file := OS.get_environment(MODEL_PATH)
	if model_file.is_empty() or not model_file.is_absolute_path() or not FileAccess.file_exists(model_file):
		return false
	var file := FileAccess.open(model_file,FileAccess.READ)
	if file==null or file.get_length()!=MODEL_BYTES or FileAccess.get_sha256(model_file)!=MODEL_SHA:
		return false
	passed=true
	return true
