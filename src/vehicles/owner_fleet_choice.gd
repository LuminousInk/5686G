class_name OwnerFleetChoice
extends RefCounted

# Private owner-only selection boundary for a full measured original fit.
# Process-local request after the existing repaired checkpoint is saved.
# No user save bytes written here, no new/legacy campaign activation,
# no auto selection or fallback for an owner-marked saved vehicle.
const Assets=preload("res://vehicles/owner_fleet_assets.gd")
const Fit=preload("res://vehicles/owner_fleet_fit.gd")
const FLAG := "LONESTAR_OWNER_FLEET_VARIANT"
const OFFER_FLAG := "LONESTAR_OWNER_FLEET_OFFER"
const OFFER_FILE := "user://owner_fleet/offer.json"
const MAX_SAVE := 8*1024*1024
static var pending: Dictionary={}
static var prepared: Dictionary={}
static var expected_launch: Dictionary={}
static var expected_checkpoint_sha: String=""
static var verified_checkpoint_text: String=""


static func reset_launch(mode: String) -> void:
	prepared.clear()
	expected_launch.clear()
	expected_checkpoint_sha=""
	verified_checkpoint_text=""
	if mode!="continue":
		pending.clear()


# Owner offer is a private manifest, not a preselected variant. A normal
# stock Continue stays stock unless the player explicitly uses Bay V.
static func test_mode() -> bool:
	return OS.get_environment("LONESTAR_OWNER_FLEET_CAMPAIGN_TEST")=="1" and OS.get_environment(OFFER_FLAG)!="1"


static func offer() -> Dictionary:
	if not Assets.enabled() or OS.get_environment(OFFER_FLAG)!="1" or OS.get_environment("LONESTAR_OWNER_FLEET_CAMPAIGN_TEST")=="1" or not OS.get_environment(FLAG).is_empty():
		return {}
	var raw:=Assets.read_bounded(OFFER_FILE,4096)
	var data=JSON.parse_string(raw.get_string_from_utf8()) if not raw.is_empty() else null
	if not data is Dictionary or not Assets.exact_keys(data,["schema","id","asset_sha256","profile_sha256"]) or not Assets.integer(data.schema,1,1):
		return {}
	var marker:Dictionary={"id":data.id,"asset_sha256":data.asset_sha256,"profile_sha256":data.profile_sha256}
	if not marker_valid(marker):
		return {}
	var rows:=Assets.registry()
	if not rows.has(marker.id) or rows[marker.id].sha256!=marker.asset_sha256:
		return {}
	var raw_profile:=Assets.read_bounded(Assets.ROOT.path_join("profiles").path_join(marker.id+".json"),Assets.MAX_INDEX)
	if raw_profile.is_empty() or Assets.digest(raw_profile)!=marker.profile_sha256:
		return {}
	return {"id":marker.id,"label":rows[marker.id].label,"marker":marker}


static func campaign_id_allowed(id:String) -> bool:
	return Assets.enabled() and (test_mode() or offer().get("id","")==id and not id.is_empty())


static func profile(id: String) -> Dictionary:
	if not campaign_id_allowed(id):
		return {}
	var allowed_offer:=offer() if not test_mode() else {}
	var rows:=Assets.registry()
	if not rows.has(id):
		return {}
	var source: Dictionary=rows[id]
	var raw: PackedByteArray=Assets.read_bounded(Assets.ROOT.path_join("profiles").path_join(id+".json"),Assets.MAX_INDEX)
	var data=JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary or not Assets.exact_keys(data,["variant_id","config","fit","calibration"]) or data.variant_id!=id or not data.config is Dictionary or not data.fit is Dictionary or not data.calibration is Dictionary:
		return {}
	if data.fit.get("asset_sha256","")!=source.sha256:
		return {}
	# Full art fit only. A chassis-only receipt cannot select in a real game.
	# Actual current runtime will repeat the same verified art/fit before build.
	var art:=Assets.load_variant(id)
	if art.is_empty():
		return {}
	var result:=Fit.validate(art,data.fit)
	art.model.free()
	if result.is_empty() or result.scope!="full":
		return {}
	var marker:Dictionary={"id":id,"asset_sha256":source.sha256,"profile_sha256":Assets.digest(raw)}
	if not test_mode() and (allowed_offer.is_empty() or allowed_offer.marker!=marker):
		return {}
	return {"id":id,"config":data.config,"fit":data.fit,"marker":marker}


static func marker_valid(marker) -> bool:
	return marker is Dictionary and Assets.exact_keys(marker,["id","asset_sha256","profile_sha256"]) and marker.id is String and Assets.matches(marker.id,"^[a-z0-9][a-z0-9_-]{0,63}$") and marker.asset_sha256 is String and Assets.matches(marker.asset_sha256,"^[a-f0-9]{64}$") and marker.profile_sha256 is String and Assets.matches(marker.profile_sha256,"^[a-f0-9]{64}$")


static func prepare_continue() -> bool:
	prepared.clear()
	expected_launch.clear()
	expected_checkpoint_sha=""
	verified_checkpoint_text=""
	var raw:=Assets.read_bounded(ConvoyState.SLOT,MAX_SAVE)
	var doc:=SaveManager.decode(raw.get_string_from_utf8())
	if doc.is_empty():
		pending.clear()
		return true # Existing ordinary Continue owns its error.
	var vehicle=doc.runtime.vehicle
	var marker = vehicle.get("owner_variant",null) if vehicle is Dictionary else null
	if not pending.is_empty() and (pending.get("checkpoint_sha256","")!=Assets.digest(raw) or marker!=null):
		pending.clear()
		return false # A changed or already marked checkpoint cannot satisfy an old stock Bay request.
	var id: String=""
	var legacy:=false
	var queued_marker=pending.get("marker",null)
	if marker!=null:
		if not marker_valid(marker) or not campaign_id_allowed(marker.id):
			return false # Never silently interpret an owner variant as stock.
		id=marker.id
	else:
		# Explicit preconfigured test/desktop owner selection only. A real Bay
		# request additionally binds actual current stored checkpoint SHA.
		if not pending.is_empty():
			if not campaign_id_allowed(str(pending.get("id",""))) or pending.get("checkpoint_sha256","")!=Assets.digest(raw):
				pending.clear()
				return false # A stale Bay request cannot fall through to ENV.
			id=str(pending.get("id",""))
		elif Assets.enabled() and test_mode():
			id=OS.get_environment(FLAG)
		legacy=not id.is_empty()
	pending.clear()
	if id.is_empty():
		return true
	if not doc.runtime.get("convoy",null) is Dictionary or not ("truck" in doc.runtime.convoy.get("fixed",[])):
		return marker==null # New/unrepaired opening stays stock.
	var chosen:=profile(id)
	if chosen.is_empty():
		return false
	if (marker!=null and chosen.marker!=marker) or (queued_marker!=null and chosen.marker!=queued_marker):
		return false
	chosen.initial_legacy=legacy
	prepared=chosen
	expected_launch=chosen.marker.duplicate(true)
	expected_checkpoint_sha=Assets.digest(raw)
	verified_checkpoint_text=raw.get_string_from_utf8()
	if verified_checkpoint_text.sha256_text()!=expected_checkpoint_sha:
		reset_launch("invalid")
		return false
	return true


static func consume() -> Dictionary:
	var chosen:=prepared
	prepared={}
	return chosen


# Startup acknowledges the actual single live vehicle before Watch loads.
# If beta reuses an old Game rather than constructing, prepared remains
# nonempty or actual marker differs: HOLD, never silent stock activation.
static func confirm_launch(car) -> bool:
	var ok: bool=is_instance_valid(car) and prepared.is_empty() and not car.variant_start_failed and car.owner_variant_marker==expected_launch
	if ok and not expected_launch.is_empty():
		ok=not expected_checkpoint_sha.is_empty() and FileAccess.get_sha256(ConvoyState.SLOT)==expected_checkpoint_sha and verified_checkpoint_text.sha256_text()==expected_checkpoint_sha
	prepared.clear()
	expected_launch.clear()
	expected_checkpoint_sha=""
	if not ok:
		verified_checkpoint_text=""
	return ok


static func take_verified_checkpoint() -> String:
	var text:=verified_checkpoint_text
	verified_checkpoint_text=""
	return text


static func queue_preconfigured_bay(game) -> bool:
	return test_mode() and queue_bay(game,OS.get_environment(FLAG),{})


static func queue_offered_bay(game,shown:Dictionary) -> bool:
	var actual:=offer()
	if actual.is_empty() or actual!=shown:return false
	return queue_bay(game,actual.id,actual.marker)


static func queue_bay(game,id:String,offered_marker:Dictionary) -> bool:
	# Explicit ordinary player Bay action; preserve signed checkpoint and
	# defer actual original vehicle construction until normal Continue.
	if not campaign_id_allowed(id) or game.watch==null or not game.convoy.active() or not ("truck" in game.convoy.fixed) or game.car.driving or not game.car.bay.near() or game.yard.defense.active or not game.car.owner_variant_marker.is_empty():
		return false
	var chosen:=profile(id)
	if chosen.is_empty() or (not offered_marker.is_empty() and chosen.marker!=offered_marker):
		return false
	if not game.saves.save_game():
		return false
	var raw:=Assets.read_bounded(ConvoyState.SLOT,MAX_SAVE)
	if raw.is_empty():
		return false
	pending={"id":id,"checkpoint_sha256":Assets.digest(raw)}
	if not offered_marker.is_empty():pending.marker=offered_marker.duplicate(true)
	return true
