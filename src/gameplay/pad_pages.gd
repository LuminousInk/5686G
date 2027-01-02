class_name PadPages
extends RefCounted

# Turns live game state into rows and details. Reads only; every action stays in its owner.
const PERKS := {
	"damage":"Weapon damage +%d","reload":"Faster reloads (%d)","metal":"+%d metal from every scrap run",
	"capacity":"Carry %d more of each stack","turret":"Turret damage +%d","discount":"Prices better by %d caps",
	"resist":"Take %d less damage per hit","max_hp":"Maximum HP +%d","vehicle_damage":"Vehicle weapon damage +%d",
	"hull":"Truck hull +%d","healing":"Food heals %d more","ap":"Shots cost %d less AP"
}
const USES := {
	"wood_scrap":"Yard walls, barricades and magazines.","metal_scrap":"Weapon mods, yard pieces and repairs.",
	"circuitry":"Optics, turrets and vehicle guns.","rubber":"Receivers, compensators and repairs."
}
const HELP := {"sensitivity":"How far the view turns for each move of the mouse.","motion":"Steps, landings and leaning move the view. Aim is never affected.","fov":"Wider shows more at the edges. Aiming still narrows it.",
	"master":"Everything at once.","sfx":"Weapons, vehicles, footsteps and menus.","music":"Score.","radio":"Broadcast volume, separate from receiver power.","radio_receiver":"Toggle receiver power. No playable station recordings are installed.",
	"window":"Borderless switches between windows faster.","vsync":"Stops tearing. Costs a little response.",
	"quality":"Low turns off reflections, bounced light and fog.","fsr":"Draws a smaller picture and rebuilds it. Faster on most cards.",
	"fsr_scale":"Share of the full picture that FSR 2 starts from.",
	"visual_preset":"Change lighting style. * waits for the storm; ! means unavailable on this renderer."}

const CONTROLS := [["Move","W A S D"],["Sprint / Jump","Shift / Space"],["Crouch","C / Ctrl"],["Fire / Aim","LMB / RMB"],["Reload","R"],["Weapons","1 - 5"],
	["Interact","E"],["Field Pad","Tab"],["Eat","H"],["Build","B"],["Yard map / Atlas","M / N"],["Start wave","V"],["Headlamp","F"],["Save / Load","F5 / F9"]]


static func row(text: String, value := "", dim := false, mark := false) -> Dictionary:
	return {"text":text,"value":value,"dim":dim,"mark":mark}


static func build(game, kind: String, cursor: int) -> Dictionary:
	match kind:
		"pad": return [items,resources,perks,quests,settings,YardPage.build][game.pad.tab].call(game,cursor)
		"shop": return shop(game)
		"bench": return bench(game,cursor)
		"plot": return PlotPage.build(game,cursor)
		"mounts","trunk": return bay(game,kind,cursor)
		"pause":
			return {"title":"PAUSE","rows":(game.front.rows() if game.front else CONTROLS).map(func(pair): return row(pair[0],pair[1])),"plain":true,"keys":[["Esc","Resume"]]+([["G","Graphics"],["Left","Slower"],["Right","Faster"],["Q","Quit"]]+([["F5","Save"],["F9","Load"],["B","Build"],["M","Map"],["F","Lamp"]] if Front.touch else []) if game.front else [])}
	return {}


static func price(game, cost: Dictionary) -> Array:
	var stats := []
	for id in cost:
		var have: int = game.bag.count(id)
		stats.append([label(id),"%d / %d" % [have,cost[id]],1 if have>=cost[id] else 2])
	return stats


static func label(id: String) -> String:
	return id.replace("_"," ").capitalize().replace("Smg","SMG").replace("Mg","MG")


static func affordable(game, cost: Dictionary) -> bool:
	return game.bag.accepts(InventoryState.payment(cost))


static func weapon_lock(game, index: int) -> String:
	if game.convoy.first_night() and index!=game.convoy.profile.job:
		return "Issued weapon only tonight"
	var owed := GunShelf.owed(game,index)
	return "Raids to hold   %d" % owed if owed else ""


static func items(game, cursor: int) -> Dictionary:
	var rows := []
	for i in game.armory.weapons.size():
		var locked := not weapon_lock(game,i).is_empty()
		rows.append(row(game.armory.weapons[i].name,"Locked" if locked else "",locked,game.armory.weapons[i].id==game.weapon.id))
	for id in ["food","water"]:
		rows.append(row("%s (%d)" % [label(id),game.bag.count(id)],"",game.bag.count(id)==0))
	for id in game.pad.junk:
		rows.append(row(game.pad.items[id].name))
	var keys := []
	if game.pad.junk:
		keys.append(["X","Scrap all"])
	if cursor<game.armory.weapons.size():
		var spec: Dictionary = game.armory.weapons[cursor]
		var lock := weapon_lock(game,cursor)
		if lock.is_empty() and game.weapon.id!=spec.id:
			keys.push_front(["Enter","Equip"])
		var mods: Array = game.armory.upgrades[spec.id]
		var damage: int = int(spec.game_damage)+game.progress.bonus("damage")+(5 if "heavy_receiver" in mods else 0)
		var clip: int = 18 if "extended_mag" in mods else 12
		var per_minute := roundi(3600.0/(int(spec.cooldown_ticks)))
		return {"rows":rows,"keys":keys,"detail":{"title":spec.name,"stats":[["DAM",str(damage)],["DPS",str(damage*per_minute/60)],
			["AP",str(maxi(0,int(spec.energy_cost)-game.progress.bonus("ap")))],["VAL",str(int(spec.value_caps))],["Ammo","%d/%d  (%d)" % [game.rounds if spec.id==game.weapon.id else game.armory.clips[spec.id],clip,game.bag.count(spec.ammo_id)]]],
			"text":"\n".join([lock if lock else ("Equipped" if spec.id==game.weapon.id else ""),", ".join(mods.map(label))]).strip_edges()}}
	if cursor<game.armory.weapons.size()+2:
		var id: String = ["food","water"][cursor-game.armory.weapons.size()]
		keys.push_front(["Enter","Eat" if id=="food" else "Drink"])
		return {"rows":rows,"keys":keys,"detail":supply(game,id)}
	return {"rows":rows,"keys":keys,"detail":scrap_preview(game)}


# Preview what one unit can restore now. The live session still decides whether
# the exchange succeeds and the receipt measures the actual change.
static func supply(game, id: String, resource := false) -> Dictionary:
	var food := id=="food"
	var stat := "HP" if food else "AP"
	var amount: int = int(game.bag.catalog.food.restore_hp)+game.progress.bonus("healing") if food else 45
	var room: int = game.progress.max_hp()-game.hp if food else 100-game.ap
	var count: int = game.bag.count(id)
	var gain := "Empty" if count==0 else ("Full" if room<=0 else "+%d" % mini(room,amount))
	var stock := "%d/%d" % [count,game.bag.limit(id)] if resource else str(count)
	var stats := [["Carried",stock],[stat+" now",gain]]
	if resource:
		stats.append(["VAL",str(int(game.bag.catalog[id].value_caps))])
	return {"title":label(id),"stats":stats,"text":"Restores up to %d %s." % [amount,stat]}


# X always processes the whole batch. Preview all returns and the first stack
# that cannot fit. InventoryState.scrap still decides and applies the exchange.
static func scrap_preview(game) -> Dictionary:
	var totals := {}
	for pickup in game.pad.junk:
		var yields: Dictionary = game.pad.items[pickup].yields
		for id in yields:
			totals[id] = totals.get(id,0)+int(yields[id])
	if totals:
		totals.metal_scrap = totals.get("metal_scrap",0)+game.progress.bonus("metal")
	var rows := []
	var shortage := ""
	for id in totals:
		var name := label(id.trim_suffix("_scrap"))
		var missing: int = totals[id]+game.bag.count(id)-game.bag.limit(id)
		if missing>0 and shortage.is_empty():
			shortage = "Need room for %d more %s" % [missing,name.to_lower()]
		rows.append([name,"+%d%s" % [totals[id]," !" if missing>0 else ""]])
	var info := "Scrap this item." if game.pad.junk.size()==1 else "Total for all %d items." % game.pad.junk.size()
	return {"title":"Scrap all","stats":rows,"text":shortage if shortage else info,"shortage":shortage}


static func resources(game, cursor: int) -> Dictionary:
	var rows := []
	for id in InventoryState.RESOURCES:
		rows.append(row(label(id),str(game.bag.count(id)),game.bag.count(id)==0))
	var id: String = InventoryState.RESOURCES[cursor]
	var actions := [["R","Drop one"],["H","Eat"],["J","Drink"]]
	if game.pad.controller and not Front.touch:
		actions = [["R","Drop one"]]
		if id in ["food","water"]:
			actions.push_front(["H","Eat"] if id=="food" else ["J","Drink"])
	if game.pad.junk:
		actions.append(["X","Scrap all"])
	if id in ["food","water"]:
		return {"rows":rows,"keys":actions,"detail":supply(game,id,true)}
	return {"rows":rows,"keys":actions,"detail":{"title":label(id),
		"stats":[["Carried","%d/%d" % [game.bag.count(id),game.bag.limit(id)]],["VAL",str(int(game.bag.catalog[id].value_caps))]],"text":USES[id]}}


static func perk_status(stats, id: String) -> String:
	if id in stats.perks:
		return "Owned"
	if stats.level()<stats.catalog[id].level:
		return "Reach level %d" % stats.catalog[id].level
	return "Ready to unlock" if stats.points()>0 else "No points left"


static func perks(game, cursor: int) -> Dictionary:
	var stats = game.progress
	var rows := []
	for id in stats.catalog:
		var perk: Dictionary = stats.catalog[id]
		rows.append(row(perk.name,"" if id in stats.perks else str(int(perk.level)),stats.level()<perk.level,id in stats.perks))
	var pick: Dictionary = stats.catalog.values()[cursor]
	var state := perk_status(stats,pick.id)
	return {"rows":rows,"keys":[["Enter","Unlock"]] if state=="Ready to unlock" else [],"detail":{"title":pick.name,"stats":[["XP",str(stats.xp)],["Points",str(stats.points())],["Status",state]],"text":PERKS.get(pick.effect,"%d") % pick.amount}}


# The stock wake objective points at the gate, but the bell cannot be rung on
# the signed first night. Keep that one entry in sync with the active watch.
static func watch_record(game, id: String) -> bool:
	return game.watch!=null and game.convoy.first_night() and id=="act1_timetable" and game.story.at(id,"wake")


static func quests(game, cursor: int) -> Dictionary:
	var list := known(game)
	if list.is_empty():
		return {"rows":[row("Nothing yet","",true)],"keys":[],"detail":{"title":"Quests","lead":"","stats":[],"text":"People in the yard will have work."}}
	var rows := list.map(func(id): return row(game.story.specs[id].title,"Done" if game.story.finished(id) else "",game.story.finished(id),id==game.story.tracked))
	var pick: String = list[mini(cursor,list.size()-1)]
	var watch_index := list.find("act1_timetable")
	if watch_index>=0 and watch_record(game,list[watch_index]):
		rows[watch_index] = row("First Watch")
		if pick==list[watch_index]:
			var hint: String = game.watch.overlay.guidance_hint
			if hint.is_empty() or not WristPad.Prefs.options.guidance:
				hint = "Review your leads on the TX-77."
			return {"rows":rows,"keys":[["Enter","TX-77 leads"]],"detail":{"title":"First Watch","lead":hint,"stats":[],"text":""}}
	var quest: QuestEngine = game.story.quests[pick]
	var log := []
	for id in quest.history:
		if quest.transitions[id].summary:
			log.push_front(quest.transitions[id].summary)
	var lead: String = game.story.objective(game.story.guide(pick))
	if not game.story.finished(pick):
		var active: Dictionary = game.story.active_guidance()
		if active.get("quest","")==pick:
			lead = String(active.get("objective",lead))
		# A deliberate expedition marker can coexist with a pending yard bell.
		if game.watch and pick=="act1_timetable" and game.story.at(pick,"wake") and game.convoy.day>1:
			var pinned: bool = game.convoy.tracked==game.convoy.route and game.convoy.route in ConvoyState.CREW
			if pinned and not game.yard.defense.active and not game.director.fighting and game.director.due()=="raid_prologue":
				lead = "Ring the yard bell when ready to defend the gate."
	return {"rows":rows,"keys":[] if game.story.finished(pick) else [["Enter","Follow"]],"detail":{"title":"Outcome" if game.story.finished(pick) else "Objective",
		"lead":lead,"stats":radio_readout(game,pick),"text":"\n\n".join(log)}}


# The wrist tube and the flat Field Pad already share these exact rows.
# Show the real relay preparation while a related quest is selected; no
# invented signal, remote action, extra marker or automatic cargo payment.
static func radio_readout(game, pick: String) -> Array:
	if pick not in ["side_dead_air","side_inez_relay"] or game.story.finished(pick):
		return []
	if game.story.has("mast_live"):
		return [["Yard mast","LIVE",1]]
	if game.story.has("has_crystal"):
		return [["Crystal","READY TO FIT",1]]
	if not game.story.at("side_dead_air","parts"):
		return []
	var dead_air: QuestEngine = game.story.quests.get("side_dead_air")
	if not dead_air or not dead_air.transitions.has("air_parts"):
		return []
	var edge: Dictionary = dead_air.transitions.air_parts
	var needed: int = int(edge.get("cost",{}).get("circuitry",0))
	if needed<=0:
		return []
	var have: int = game.bag.count("circuitry")
	return [["Circuitry","%d / %d"%[have,needed],1 if have>=needed else 2]]


# Quests the player has been given, open ones first.
static func known(game) -> Array:
	var all: Array = game.story.specs.keys().filter(func(id): return game.story.quests[id].stage not in ["locked","available"] or game.story.offered(id))
	return all.filter(func(id): return not game.story.finished(id))+all.filter(game.story.finished)


static func settings(game, cursor: int) -> Dictionary:
	var rows := []
	for option in GameSettings.ROWS:
		rows.append(row(option[1],"< %s >" % game.pad.setting_text(option[0])))
	var pick: Array = GameSettings.ROWS[cursor]
	var detail := {"title":pick[1],"stats":[[pick[2],game.pad.setting_text(pick[0]),1]],"text":HELP[pick[0]]}
	# Both the original wrist tube and its compact flat fallback render
	# this live lead. A powered receiver is not proof of a broadcast.
	if pick[0] in ["radio_receiver","radio"]:
		detail.lead = receiver_status(game)
	return {"rows":rows,"keys":[["Right","More"],["Left","Less"]],"detail":detail}


static func shop(game) -> Dictionary:
	var ticket = game.ticket
	var sides := [[],[]]
	for id in ticket.GOODS:
		sides[0].append(row("%s (%d)" % [label(id),game.bag.count(id)],str(ticket.unit_price(id,false)),game.bag.count(id)==0))
		sides[1].append(row("%s (%d)" % [label(id),ticket.merchant.count(id)],str(ticket.unit_price(id,true)),game.bag.count("caps")<ticket.unit_price(id,true)))
	return {"title":"BARTER","split":sides,"heads":["Sell","Buy (%d)" % ticket.merchant.count("caps")],
		"note":ticket.note,"keys":[["Enter","Confirm" if ticket.pending else "Trade 1"],["Esc","Leave"]]}


static func bench(game, cursor: int) -> Dictionary:
	var arm = game.armory
	var rows := []
	for id in arm.MODS:
		var fitted: bool = arm.has_mod(id)
		var ready := affordable(game,arm.MODS[id])
		rows.append(row(label(id),"",not ready and not fitted,fitted))
	var pick: String = arm.MODS.keys()[cursor]
	var has: bool = arm.has_mod(pick)
	var damage: int = game.gun_damage()
	var change: Array = {"heavy_receiver":["Damage",damage,damage+5],"extended_mag":["Magazine",12,18],"optic":["Aim zoom",54,37],"compensator":["Recoil",100,40]}[pick]
	var unit: String = {"optic":"°","compensator":"%"}.get(pick,"")
	var result := "%d%s fitted" % [damage if pick=="heavy_receiver" else change[2],unit] if has else "%d%s to %d%s" % [change[1],unit,change[2],unit]
	return {"title":"WORKBENCH","rows":rows,"keys":[["Enter","Fit"],["Esc","Leave"]],"detail":{"title":game.weapon.name+"  /  "+label(pick),
		"stats":[[change[0],result,1]]+([] if has else price(game,arm.MODS[pick])),"text":"Already on this weapon." if has else "Parts carried / needed."}}


# Read the real receiver preference and existing story decisions. No audio
# is named as playing: this current package has no authenticated broadcast
# recording, and selecting a story format is not itself a waveform.
static func receiver_status(game) -> String:
	if GameSettings.value("radio_receiver")<=0.0:
		return "RADIO OFF"
	if GameSettings.value("radio")<=0.0:
		return "RADIO MUTED"
	if is_instance_valid(game.story) and game.story.has("radio_news"):
		return "NEWS / NO AUDIO"
	if is_instance_valid(game.story) and game.story.has("radio_music"):
		return "MUSIC / NO AUDIO"
	if is_instance_valid(game.story) and game.story.has("mast_live"):
		return "MAST LIVE / NO SIGNAL"
	return "RADIO / NO SIGNAL"


static func receiver_action() -> Array:
	return ["H","Radio on" if GameSettings.value("radio_receiver")<=0.0 else "Radio off"]


static func bay(game, kind: String, cursor: int) -> Dictionary:
	var car = game.car
	var rows := []
	var page := {"title":"VEHICLE" if kind=="mounts" else "TRUNK","rows":rows}
	if kind=="trunk":
		for id in game.bag.catalog:
			rows.append(row(label(id),"%d | %d" % [game.bag.count(id),car.trunk.count(id)],game.bag.count(id)+car.trunk.count(id)==0))
		var id: String = game.bag.catalog.keys()[cursor]
		page.keys = [["F","Store"],["G","Take"],["R","Repair"],receiver_action(),["Esc","Leave"]]
		if Front.touch:page.keys = [["Up","Previous"],["Down","Next"]]+page.keys
		page.detail = {"title":label(id),"lead":receiver_status(game),"stats":[["Pack",str(game.bag.count(id))],["Trunk",str(car.trunk.count(id))],["Hull","%d / %d" % [car.hp,car.max_hull()]]],"text":"Repair uses 2 metal and 1 rubber."}
		return page
	for id in car.mods:
		var fitted: bool = car.mounts[car.mods[id].slot]==id
		var ready := affordable(game,car.mods[id].cost)
		rows.append(row(label(id),"",not ready and not fitted,fitted))
	var pick: String = car.mods.keys()[cursor]
	var spec: Dictionary = car.mods[pick]
	page.keys = [["Enter","Fit"],["X","Clear"],["R","Repair"],receiver_action(),["Esc","Leave"]]
	if not car.bay.owner_offer.is_empty():
		page.keys.insert(3,["V",str(car.bay.owner_offer.label)])
	elif not Front.touch and OS.get_environment("LONESTAR_OWNER_FLEET")=="1" and OS.get_environment("LONESTAR_OWNER_FLEET_CAMPAIGN_TEST")=="1" and not OS.get_environment("LONESTAR_OWNER_FLEET_VARIANT").is_empty() and game.watch!=null and game.convoy.active() and ("truck" in game.convoy.fixed) and car.owner_variant_marker.is_empty():
		page.keys.insert(3,["V","Owner vehicle"])
	if Front.touch:page.keys = [["Up","Previous"],["Down","Next"]]+page.keys
	page.detail = {"title":label(pick),"lead":receiver_status(game),"stats":[["Slot",label(spec.slot)],["Damage",str(int(spec.damage))],["Hull","%d / %d" % [car.hp,car.max_hull()]]]+price(game,spec.cost),
		"text":"Repair uses 2 metal and 1 rubber." if car.bay.near() else "Park the truck within seven metres of the terminal."}
	return page
