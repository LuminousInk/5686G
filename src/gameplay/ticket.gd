extends RefCounted

const GOODS := ["food","ammo","metal_scrap"]
var game
var quest := QuestEngine.new()
var merchant := InventoryState.new()
var spec: Dictionary
var cues := {}
var actions := {}
var choices := []
var shopping := false
var pending := 0
var pilot := OmniLight3D.new()


func _init(session) -> void:
	game = session
	merchant.setup(game.bag.catalog.values(),{"caps":150,"food":5,"ammo":80,"metal_scrap":60})
	var script_data: Dictionary = game.data("dialogue/ticket")
	for record in game.data("quests/act1_quests").quests:
		if record.id == script_data.quest_id:
			spec = record
			quest.setup(spec)
	for cue in script_data.cues:
		cues[cue.id] = cue.lines
	for event in script_data.event_cues:
		actions[event.cue] = event.transition_id
	pilot.light_color = Color("ff9635")
	pilot.omni_range = 3
	pilot.light_energy = 5
	pilot.position = Vector3(.8,1.45,-8.5)
	pilot.visible = false
	game.add_child(pilot)


func inspect_tag() -> bool:
	if not quest.advance("pilot_tag_found",game.bag):
		return false
	game.notify("No. 6 ready   ·   Return to Ticket")
	return true


func close() -> void:
	game.conversation.close()
	shopping = false
	pending = 0
	choices.clear()
	game.modal = ""


# Interpret the three guard forms present in Ticket's JSON. Never evaluate source.
func allowed(line: String) -> bool:
	var args := line.split('"')
	if ".can_apply(" in line:
		return quest.available(args[1])
	if ".is_stage(" in line:
		return quest.stage == args[3]
	if ".has_flag(" in line:
		return quest.flags.has(args[1])
	return not ("[if " in line)


func open_cue(id: String) -> bool:
	if id == "END":
		close()
		return true
	if id=="advice":
		return game.conversation.start("ticket")
	if not cues.has(id):
		return false
	if actions.has(id):
		if not quest.advance(actions[id],game.bag):
			game.notify("Check cap capacity")
			return false
		pilot.visible = quest.flags.has("pilot_light_resolved")
		if pilot.visible:
			game.progress.gain(80)
			game.audio.cue("locomotive.no6.steam_hiss")
	if id == "shop":
		shopping = true
		show_shop()
		return true
	choices.clear()
	var lines := PackedStringArray()
	var active := true
	var matched := false
	for raw in cues[id]:
		var line: String = raw.strip_edges()
		if line.begins_with("if ") or line.begins_with("elif ") or line == "else":
			active = not matched and allowed(line)
			matched = matched or active
		elif active and line.begins_with("- ") and allowed(line):
			choices.append(line.get_slice("=> ",1))
			lines.append("%d    %s" % [choices.size(),line.substr(2).get_slice(" [if",0).get_slice(" =>",0)])
		elif active and line.begins_with("Ticket:"):
			lines.append(line.trim_prefix("Ticket: "))
	if id=="start":
		choices.append("advice")
		lines.append("%d    Ask about the barricades" % choices.size())
	if choices.is_empty():
		choices.append("END")
		lines.append("1    Leave")
	game.modal = "T I C K E T\n\n"+"\n".join(lines)
	return true


func unit_price(id: String, buying: bool) -> int:
	var base := int(game.bag.catalog[id].value_caps)
	return maxi(1,base-game.progress.bonus("discount")) if buying else mini(base,6 if game.progress.bonus("discount") else base)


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


func show_shop(note := "") -> void:
	var greeting: String = cues.shop[0].trim_prefix("Ticket: ")
	var text := greeting+"\n\nTICKET   /   TRADE       %d caps   •   %d merchant\n\n" % [game.bag.count("caps"),merchant.count("caps")]
	for i in GOODS.size():
		var id: String = GOODS[i]
		text += "%s   %d owned   /   %d stocked     %d Buy    %d Sell\n" % [id.capitalize(),game.bag.count(id),merchant.count(id),2*i+1,2*i+2]
	game.modal = text+"\n"+note+"    Esc   Leave"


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
			show_shop("%s 1 %s for %d caps?   %d Confirm" % ["Buy" if buy else "Sell",id,unit_price(id,buy),index])
			return true
		pending = 0
		var ok := trade(id,1,buy)
		show_shop("Traded" if ok else "Check stock, caps or capacity")
		return ok
	return index > 0 and index <= choices.size() and open_cue(choices[index-1])
