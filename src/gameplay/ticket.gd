extends RefCounted

# Ticket's trade shelves and No. 6's pilot lamp; Randy is the yard foreman. What Ticket says lives with everybody else's words in content/story/talk.
const GOODS := ["food","ammo","metal_scrap"]
var game
var merchant := InventoryState.new()
var shopping := false
var pending := 0
var note := ""
var pilot := OmniLight3D.new()
var quest: QuestEngine:
	get:
		return game.story.quests["act1_pilot_light"]
var choices: PackedStringArray:
	get:
		return game.hud.screen.choices()


func _init(session) -> void:
	game = session
	merchant.setup(game.bag.catalog.values(),{"caps":150,"food":5,"ammo":80,"metal_scrap":60})
	pilot.light_color = Color("ff9635")
	pilot.omni_range = 3
	pilot.light_energy = 5
	pilot.position = Vector3(.8,1.45,-8.5)
	pilot.visible = false
	game.add_child(pilot)
	game.story.fired.connect(func(_event): pilot.visible = game.story.has("pilot_light_resolved"))


func engine_hint() -> String:
	return "Find Randy in Engine Bay 3" if game.story.engine_diagnostic_ready() else "Repair Randy first (3 circuitry)"


func engine_redirect() -> bool:
	if quest.stage!="inspect":
		return false
	game.notify("Ask Randy in Engine Bay 3 to inspect No. 6." if game.story.engine_diagnostic_ready() else "Repair Mr. Handy Randy first (3 circuitry).")
	return true # Actual engine use directs to the mechanic, never advances the quest.


func randy_diagnostic(body: Node) -> bool:
	# A diagnostic is a real repaired Mr. Handy ray interaction, not engine/paper USE.
	if not is_instance_valid(body) or body.get_meta("asset_tag","")!="npc.mr_handy_randy" or game.aim(3.5)!=body or game.hp<=0 or game.modal or game.car.driving or game.yard.selected>=0 or game.yard.defense.active:
		return false
	if quest.stage!="inspect" or not game.story.engine_diagnostic_ready() or not game.story.diagnose_engine():
		return false
	# A successful report deserves its own acknowledgement, not another repair sound.
	if game.watch!=null:
		game.watch.cue("diagnostic")
	game.notify("Randy reports: gate changes 6:40 / star mark.")
	game.news.say("Randy","Service link: GATE CHANGES 6:40, extra entry marked with a star, boss.")
	game.news.say("Randy","Reactor warm, pilot out. Spare power: clinic or freight, not both.")
	return true


func close() -> void:
	game.conversation.close()
	shopping = false
	pending = 0
	game.modal = ""


# Compatibility for the old b660 tests and external callers. Dialogue and rewards
# always run through Story; never create a second quest authority.
func open_cue(id: String) -> bool:
	match id:
		"start":
			return game.conversation.start("ticket")
		"advice":
			return game.conversation.start("ticket",null,"advice")
		"shop":
			open_shop()
			return true
		"END":
			close()
			return true
	return false


func open_shop() -> void:
	shopping = true
	show_shop("Look all you like. Looking is still free.")


func unit_price(id: String, buying: bool) -> int:
	var base := int(game.bag.catalog[id].value_caps)
	var cost := maxi(1,base-game.progress.bonus("discount"))
	# Never pays more than it charges.
	return cost if buying else mini(cost,6 if game.progress.bonus("discount") else base)


func trade(id: String, quantity: int, buying: bool) -> bool:
	if not shopping or not GOODS.has(id) or quantity <= 0 or quantity > game.bag.catalog[id].max_stack:
		return false
	var n := quantity if buying else -quantity
	var price := n*unit_price(id,buying)
	var mine := {id:n,"caps":-price}
	var theirs := {id:-n,"caps":price}
	if not game.bag.accepts(mine) or not merchant.accepts(theirs):
		return false
	game.bag.exchange(mine)
	merchant.exchange(theirs)
	game.audio.cue("trade.cap")
	return true


func show_shop(text := "") -> void:
	note = text
	game.modal = "QUARTERMASTER / TRADE"


func choose(index: int) -> bool:
	if game.conversation.active:
		return game.conversation.choose(index)
	if shopping:
		if index < 1 or index > 6:
			return false
		var id: String = GOODS[(index-1)/2]
		var buy := index%2 == 1
		if index != pending:
			pending = index
			show_shop("%s 1 %s for %d caps?" % ["Buy" if buy else "Sell",PadPages.label(id),unit_price(id,buy)])
			return true
		pending = 0
		var ok := trade(id,1,buy)
		show_shop("Traded" if ok else "Check stock, caps or capacity")
		return ok
	# A paper held up to read.
	if game.modal:
		close()
		return true
	return false
