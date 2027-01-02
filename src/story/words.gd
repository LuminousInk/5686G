class_name StoryWords
extends Node

# The story's memory, and the short words dialogue files use to read and change it.
signal moved(quest: String, stage: String)
signal fired(event: String)
const FAITH := {"lone_star":"The railroad","roundhouse":"The yard","palo_pinto_ranch":"Palo Pinto","temple":"Temple"}
var game
var specs := {}
var quests := {}
var owners := {}
var flags := {}
var marks := {}
var reputation := {}
var regard := {}
var order := []
var tracked := ""
var places := {}
# Papers and labels a person has read. Not quest state, but remembered.
var read := {}
# Ephemeral Mabel response result; never persisted or used as a quest flag.
var _mabel_purchase_ok := false
var _mabel_water_ok := false
var _lottie_recovery := 0
var _cass_spares_ok := false
var _blackland_provisions_ok := false
var _triage_handoff_ok := false


# Dialogue vocabulary. Short names, because writers type them.
func has(flag: String) -> bool:
	return flags.has(flag) or marks.has(flag)


func can(id: String) -> bool:
	return owners.has(id) and quests[owners[id]].available(id) and quests[owners[id]].transitions[id].get("needs",[]).all(has)


func at(quest: String, stage: String) -> bool:
	return quests[quest].stage==stage


func finished(quest: String) -> bool:
	return quests[quest].stage in specs[quest].terminal_stages


func rep(who: String) -> int:
	return int(reputation.get(who,0))+int(regard.get(who,0))


func perk(id: String) -> bool:
	return id in game.progress.perks


func was(trade: String) -> bool:
	return marks.has("was_"+trade)


func carry(id: String) -> int:
	return game.bag.count(id)


# The yard's supply locker can only be emptied once, including after a load.
func locker() -> bool:
	return not game.looted.has("locker")


func level() -> int:
	return game.progress.level()


# A building of this faction, or of any at all, standing on a plot.
func built(faction := "") -> bool:
	for site in game.plots.sites:
		if site.building and game.plots.catalog[site.building].size!="wall" and (faction.is_empty() or game.plots.catalog[site.building].faction==faction):
			return true
	return false


func mark(flag: String) -> bool:
	if marks.has(flag):
		return false
	marks[flag] = true
	fired.emit(flag)
	return true


func like(who: String, amount: int) -> void:
	regard[who] = clampi(int(regard.get(who,0))+amount,-20,20)
	game.notify("%s %s you" % [FAITH.get(who,who.capitalize()),"will remember that about" if amount>0 else "holds that against"])


func give(id: String, amount: int) -> bool:
	if not game.bag.exchange({id:amount}):
		game.notify("No room for that" if amount>0 else "You do not have that")
		return false
	game.notify("%s%d %s" % ["+" if amount>0 else "",amount,PadPages.label(id)])
	return true


# Mabel's posted 4-cap meal is one inventory transaction, including the
# existing food stack limit. The read-only offer and final commit both check.
func can_buy_mabel_food() -> bool:
	return game.bag.accepts({"caps":-4,"food":1})


func buy_mabel_food() -> void:
	_mabel_purchase_ok = game.bag.exchange({"caps":-4,"food":1})
	if _mabel_purchase_ok:
		game.notify("-4 Caps   ·   +1 Food")
	else:
		game.notify("No sale · Check caps or room for food")


func mabel_purchase_succeeded() -> bool:
	return _mabel_purchase_ok


# Mabel's promised cup is one small, real, once-per-campaign act of
# hospitality. The read-only offer and the commit both respect bag capacity.
func can_claim_mabel_water() -> bool:
	return marks.size()<400 and not has("mabel_water_once") and game.bag.accepts({"water":1})


func claim_mabel_water() -> void:
	_mabel_water_ok = can_claim_mabel_water() and game.bag.exchange({"water":1})
	if _mabel_water_ok:
		mark("mabel_water_once")
		game.notify("+1 Water")
	else:
		game.notify("No water taken")


func mabel_water_succeeded() -> bool:
	return _mabel_water_ok


# A short paid recuperation at the actual Railhead Hotel. It never moves
# the player, changes the day, or substitutes for the doctor's treatment.
func can_buy_lottie_recovery() -> bool:
	return game.hp>0 and game.hp<game.progress.max_hp() and not game.yard.defense.active and not game.car.driving and game.bag.accepts({"caps":-3})


func buy_lottie_recovery() -> void:
	_lottie_recovery = 0
	if not can_buy_lottie_recovery() or not game.bag.exchange({"caps":-3}):
		game.notify("No sale")
		return
	_lottie_recovery = mini(20,game.progress.max_hp()-game.hp)
	game.hp += _lottie_recovery
	game.notify("-3 Caps   ·   +%d HP" % _lottie_recovery)


func lottie_recovery_succeeded() -> bool:
	return _lottie_recovery>0


# Cass deals in a single genuine small lot of repair supplies. Keep the
# whole price and both resources atomic; no free inventory on a full pack.
const CASS_SPARES := {"caps":-8,"rubber":2,"metal_scrap":2}


func can_buy_cass_spares() -> bool:
	return game.convoy.active() and marks.size()<400 and not has("cass_spares_bought") and game.bag.accepts(CASS_SPARES)


func buy_cass_spares() -> void:
	_cass_spares_ok = can_buy_cass_spares() and game.bag.exchange(CASS_SPARES)
	if _cass_spares_ok:
		mark("cass_spares_bought")
		game.notify("-8 Caps   ·   +2 Rubber   +2 Metal")
	else:
		game.notify("No sale")


func cass_spares_succeeded() -> bool:
	return _cass_spares_ok


# A medical-case handoff has one authored quest transaction. Keep the
# immediate result ephemeral, just like existing shop response callbacks.
# Do not claim a successful delivery/sale when the cap stack refuses it.
func handoff_triage_case(id: String) -> void:
	_triage_handoff_ok = false
	if id not in ["triage_give","triage_sell"] or not can(id):
		return
	var caps_before: int = game.bag.count("caps")
	var food_before: int = game.bag.count("food")
	var water_before: int = game.bag.count("water")
	var xp_before: int = game.progress.xp
	_triage_handoff_ok = apply(id)
	if not _triage_handoff_ok:
		return
	# Report what actually entered the bag; authored food and water can
	# fit only partially. Leave existing standing and level cues intact.
	var receipt := "+%d Caps / +%d XP" % [game.bag.count("caps")-caps_before,game.progress.xp-xp_before]
	if id=="triage_give":
		receipt += " / +%d Food / +%d Water" % [game.bag.count("food")-food_before,game.bag.count("water")-water_before]
	say("Clinic receipt" if id=="triage_give" else "Case sold",receipt)


func triage_handoff_succeeded() -> bool:
	return _triage_handoff_ok


# The actual drugstore skirmish completion earns one Temple friendship
# acknowledgement from the local law. Collecting the case alone is not it.
func can_report_rusk_alley() -> bool:
	return has("alley_quiet") and not has("rusk_alley_thanks") and marks.size()<400 and (regard.has("temple") or regard.size()<20)


func report_rusk_alley() -> void:
	if can_report_rusk_alley() and mark("rusk_alley_thanks"):
		like("temple",1)


# When the actual House Special partnership is resolved, Blackland's
# working cold room gives Mabel a real local bulk-food price.
const BLACKLAND_PROVISIONS := {"caps":-8,"food":3}


func can_buy_blackland_provisions() -> bool:
	return has("abernathy_partner") and game.bag.accepts(BLACKLAND_PROVISIONS)


func buy_blackland_provisions() -> void:
	_blackland_provisions_ok = can_buy_blackland_provisions() and game.bag.exchange(BLACKLAND_PROVISIONS)
	if _blackland_provisions_ok:
		game.notify("-8 Caps   ·   +3 Food")
	else:
		game.notify("No sale")


func blackland_provisions_succeeded() -> bool:
	return _blackland_provisions_ok


# Dialogue and notices refer to the same controls that are actually visible.
func touch_controls() -> bool:
	return Front.touch


func learn(amount: int) -> void:
	var before: int = game.progress.level()
	game.progress.gain(amount)
	if game.progress.level()>before:
		game.notify("Level %d   ·   %s" % [game.progress.level(),"PAD > Perks" if touch_controls() else "Tab) Pick a perk"])


# Quartermaster's shelves, opened from the conversation.
func trade() -> void:
	game.ticket.open_shop()


func say(who: String, text: String) -> void:
	game.news.say(who,text)


# Told something worth remembering: a flag, and an event for any quest that was waiting for it.
func hear(event: String) -> void:
	mark(event)
	fire(event)


# The first neighbors settle a quest; later ones settle only themselves.
func settle_in(kindly: bool) -> void:
	if not apply("near_keep" if kindly else "near_break"):
		give("caps",15 if kindly else 25)


func hurt() -> bool:
	return game.hp<game.progress.max_hp()


func mend() -> void:
	game.hp = game.progress.max_hp()
	game.notify("Patched up")


func ring() -> void:
	game.conversation.close()
	game.ticket.close()
	game.director.ring()


func loop() -> void:
	game.director.sites.course()


func apply(_id: String) -> bool:
	return false


func fire(event: String) -> void:
	fired.emit(event)


# Speakers' names arrive in capitals. Give them back their case and keep their spaces.
static func title(text: String) -> String:
	return " ".join(Array(text.split(" ")).map(func(word): return word.left(1)+word.substr(1).to_lower()))
