extends RefCounted

const Stops = preload("res://beta/stops.gd")


# Validate authored mutations once on save/restore; never prefetch rooms or modify live state.
static func valid_world_changes(game, changes: Dictionary, legacy_ids: Array) -> bool:
	var catalog: Dictionary = game.corridor.sectors.catalog
	for sector in changes:
		if not catalog.has(sector):
			return false
	var remaining := {}
	for id in legacy_ids:
		remaining[id] = true
	var scan: Array = changes.keys() if remaining.is_empty() else catalog.keys()
	for sector in scan:
		var data = game.data("zones/"+String(sector))
		if not data is Dictionary or data.get("id","")!=sector or data.get("xz",[])!=catalog[sector].xz:
			return false
		var authored := {}
		for item in data.get("objects",[]):
			var role: String = item.asset_tag
			authored[item.instance_id] = role
			if role.get_slice(".",1) in InventoryState.RESOURCES:
				remaining.erase(item.instance_id)
		for id in changes.get(sector,{}):
			var row: Dictionary = changes[sector][id]
			var role: String = authored.get(id,"")
			match row.kind:
				"looted":
					# A side quest since removed left this record at five stops. Older saves still load.
					if id == Stops.RETIRED and Stops.SOUND.has(sector):
						continue
					if role.get_slice(".",1) not in InventoryState.RESOURCES:
						return false
				"opened":
					if role not in ["landmark.vault25_door","landmark.corporate_vault"]:
						return false
				"killed":
					if not game.corridor.encounters.valid_killed_member(sector,id):
						return false
				"drop":
					var suffix: String = String(id).trim_prefix("drop_")
					if not role.is_empty() or not String(id).begins_with("drop_") or not suffix.is_valid_int():
						return false
					if int(suffix)<0 or str(int(suffix))!=suffix:
						return false
					var at: Array = row.pos
					if Vector3(at[0],at[1],at[2]).length()>990.001:
						return false
				_:
					return false
	return remaining.is_empty()
