extends RefCounted

# Services are attached to individual physical contacts. Farm yields come
# out of the six existing supplies and each claim follows the campaign day.
const RangeBook = preload("res://world/rangers/range.gd")
const CROPS := {
	"brushy_wells":["Fill canteens",{"water":3},"3 water"],
	"bee_cave":["Pick prickly pears",{"food":1,"water":1},"1 food and 1 water"],
	"creedmoor":["Gather maize",{"food":3},"3 food"]}
const DUTY := {
	"ut":["Sgt. Vela","Draw patrol issue","At UT we keep the road west to Bee Cave open."],
	"radio":["Ada Cruz","Call the supply posts","The north road runs past Brushy Wells to Elgin."],
	"east":["Cal Finch","Check the east road","Creedmoor sends grain to the clinic at Buda Crossing."]}


static func tag(body: StaticBody3D,id: String,person: String,role: String) -> void:
	body.set_meta("ranger_contact",id)
	body.set_meta("contact_name",person)
	body.set_meta("contact_role",role)
	body.set_meta("faction","rangers")


static func claimed(game,id: String,token: String) -> bool:
	return game.saves.deltas.sectors.get(id,{}).has(token)


static func date_key(game) -> String:
	return "ranger_share_%02d"%game.story.day


static func prompt(game,body: StaticBody3D) -> String:
	var key: String = body.get_meta("ranger_contact")
	var name: String = body.get_meta("contact_name")
	var role: String = body.get_meta("contact_role")
	if role=="greet":
		return "Talk to "+name
	if role=="issue":
		if game.story.locked("rangers")!="":
			return name+"   ·   Ranger post"
		if key=="ut" and (not game.story.has("badge") or claimed(game,"capitol",date_key(game))):
			return "Talk to "+name
		return name+"   ·   "+DUTY[key][1]
	if key=="elgin_switch":
		return name+"   ·   Sell 2 food for 7 caps"
	if key=="buda_crossing":
		return name+"   ·   Restore 45 HP for 5 caps" if game.hp<game.progress.max_hp() else "Talk to "+name
	if key in CROPS:
		if claimed(game,key,date_key(game)):
			return name+"   ·   Today's share collected"
		return name+"   ·   "+CROPS[key][0]
	return "Talk to "+name


static func report(game,contact: StaticBody3D) -> bool:
	var id: String = contact.get_meta("ranger_contact")
	var name: String = contact.get_meta("contact_name")
	var role: String = contact.get_meta("contact_role")
	var changes := {}
	var note := ""
	var key := date_key(game)
	if role=="greet":
		note = contact.get_meta("line")
	elif role=="issue":
		if game.story.locked("rangers")!="":
			note = "Pike won't send supplies to the Comanches."
		elif id=="ut" and not game.story.has("badge"):
			note = "Pike issues warrants at the Capitol. Bring one back for ammunition."
		elif id=="ut" and not claimed(game,"capitol",key):
			changes = {"ammo":9}
			note = "Patrol issue   +9 ammo"
		elif id=="radio":
			var ready := PackedStringArray()
			for site: String in CROPS:
				if not claimed(game,site,key):
					ready.append(RangeBook.sites[site].title)
			note = "Today's loads are in." if ready.is_empty() else "Ready   ·   "+", ".join(ready)
		else:
			note = DUTY[id][2]
	elif id=="elgin_switch":
		changes = {"food":-2,"caps":7}
		note = "Elgin grain exchange   −2 food   +7 caps"
	elif id=="buda_crossing":
		var healing := mini(game.progress.max_hp()-game.hp,45)
		if healing>0:
			changes = {"caps":-5}
			note = "Caravan clinic   +%d HP   −5 caps"%healing
		else:
			note = "You're in good shape. There's a pump north of the Capitol."
	elif id in CROPS:
		if claimed(game,id,key):
			note = RangeBook.sites[id].note
		else:
			changes = CROPS[id][1]
			note = "Day %d   ·   Collected %s"%[game.story.day,CROPS[id][2]]
	if not changes.is_empty():
		if not game.bag.exchange(changes):
			note = "Make room in your pack."
			for item: String in changes:
				if changes[item]<0 and game.bag.count(item)<-changes[item]:
					note = "You'll need %d %s."%[-changes[item],item]
		elif id=="buda_crossing":
			game.hp = mini(game.progress.max_hp(),game.hp+45)
		elif id in CROPS or id=="ut":
			var district := "capitol" if id=="ut" else id
			game.saves.deltas.record(district,key,{"kind":"looted"})
	game.notify(name+"   ·   "+note)
	return true
