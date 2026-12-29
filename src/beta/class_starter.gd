extends RefCounted
# Existing class mark is the sole receipt. Never pay an old save or a second selection.
# Every add uses the actual six-resource catalog and atomic InventoryState exchange.
const PROFILES := {
	"class_white_assaultron": {
		"label": "White Assaultron",
		"supplies": {"circuitry":3,"rubber":2},
		"summary": "+3 Circuitry · +2 Rubber",
		"suggested_perk": "junkyard_mechanic"
	},
	"class_armored_vault_dweller": {
		"label": "Armored Vault Dweller",
		"supplies": {"food":1,"water":1},
		"summary": "+1 Food · +1 Water",
		"suggested_perk": "toughness"
	}
}

static func commit(game, id: String) -> bool:
	if not PROFILES.has(id):
		return false
	for chosen in PROFILES:
		if game.story.has(chosen):
			return chosen==id
	if not game.story.order.is_empty() or game.story.has("old_save"):
		return false
	var supplies: Dictionary = PROFILES[id].supplies
	if not game.bag.exchange(supplies):
		return false
	# exchange is synchronous; no new mark can appear between the guard and here.
	return game.story.mark(id)
