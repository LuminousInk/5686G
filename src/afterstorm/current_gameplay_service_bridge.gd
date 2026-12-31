extends "res://afterstorm/current_service_bridge.gd"

# Current default desktop gameplay-only source profile. The original service cues
# and physical legacy No.6 attachments are not mounted or synthesized.
const StrictBridge := preload("res://afterstorm/current_service_bridge.gd")
const ExactGrid := preload("res://afterstorm/audio/grid_effects_current.gd")
const Grid := preload("res://afterstorm/current_gameplay_grid.gd")
const Profile := preload("res://afterstorm/gameplay_service_profile.gd")
const PublicRaw := preload("res://afterstorm/public_source_closure.gd")

# The original manual line sequence now uses the existing current Weather.
# The authored campaign still owns its due front, timing, mark and raid.
class GameplayStorm:
	var game
	func _init(session) -> void:
		game=session
	func active() -> bool:
		return game.storm!=null and game.storm.phase!=Weather.Phase.CALM
	func begin() -> bool:
		if not game.storm:return false
		if active():
			if game.storm.phase in [Weather.Phase.FAR,Weather.Phase.NEAR,Weather.Phase.INSIDE]:return true
			game.notify("The front is clearing. Wait for calm.")
			return false
		if game.storm.owed>=0. or (game.story.at("act1_timetable","waybill") and not game.story.has(Weather.MARK)):
			game.notify("The campaign storm is due. Ground these posts when the front arrives.")
			return false
		return game.storm.begin_service()

func setup(_session, _exact_asset_closure_verified: bool, _route_geometry_verified: bool) -> bool:
	return false

func setup_gameplay_only(session, exact_gameplay_asset_closure_verified: bool, route_geometry_verified: bool, roof_and_post_support_verified: bool, raw_source) -> bool:
	if not Profile.wants_gameplay() or game!=null or not raw_source is PublicRaw:
		return false
	if not exact_gameplay_asset_closure_verified or not route_geometry_verified or not roof_and_post_support_verified or not StrictBridge.source_available():
		return false
	if not session or not session.storm or not session.score or not session.score.bank or not session.get_parent().lighting:
		return false
	if not is_inside_tree() or not is_instance_valid(get_parent()) or get_parent().get_parent()!=session or not global_transform.is_equal_approx(session.global_transform):
		return false
	if not session.watch or not session.convoy.active() or session.convoy.day<2 or not session.story.has("first_watch"):
		return false
	if not session.armory or session.armory.has_signal("contacted"):
		return false
	for other in session.get_parent().find_children("AfterstormServiceBridge","Node3D",true,false):
		if other!=self:return false
	var yard: Dictionary=session.data("zones/roundhouse_greybox").yard
	if yard.angles.size()!=9:return false
	var bank: SoundBank=session.score.bank
	var book: Variant=JSON.parse_string(FileAccess.get_file_as_string(ExactGrid.MANIFEST))
	if not book is Dictionary or not book.get("sounds") is Dictionary:
		return false
	var effects: Dictionary=book.sounds
	for id: String in ExactGrid.IDS:
		if not effects.has(id) or (bank.has(id) and bank.sounds[id]!=effects[id]):return false
		for path: String in effects[id].get("files",[]):
			if not path.begins_with("res://afterstorm/audio/grid_"):return false
			var stream := ResourceLoader.load(path,"AudioStream") as AudioStream
			if not stream or stream.get_length()<=0. or (bank.streams.has(path) and bank.streams[path]!=stream):return false
	if not ExactGrid.install(bank,raw_source):return false
	game=session
	name="AfterstormServiceBridge"
	weather=GameplayStorm.new(game)
	skyline=StrictBridge.ExistingYardLights.new(self,game)
	grid=Grid.new()
	add_child(grid)
	grid.setup(game)
	set_meta("afterstorm_visual_scope","two_original_breakers_nine_current_bay_lights_no_legacy_mounts")
	set_meta("afterstorm_audio_profile","original_grid7_only_no_legacy_service_cues")
	return true

func mount_directional_watch(_actual_all_mounts_verified: bool) -> bool:
	return false

func campaign_ready() -> bool:
	return game!=null and game.watch!=null and game.convoy.active() and game.convoy.day>=2 and game.story.has("first_watch")

func allow_after_intro(value: bool) -> void:
	super.allow_after_intro(value and campaign_ready())

func focus_breaker(body: Node) -> String:
	if not campaign_ready():return ""
	var label := super.focus_breaker(body)
	if not label.is_empty() and not grid.engaged:
		return "Test storm line"
	return label
