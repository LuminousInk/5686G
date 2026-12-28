class_name Story
extends StoryWords

# Every quest in one place: what stage each is at, what people remember, and who thinks what of the player.
# Quests share one set of flags and one reputation. Dialogue reads and writes through this object by name.
func _init(session) -> void:
	game = session
	name = "Story"
	places = game.data("story/places").places
	for record in game.data("story/quests").quests:
		specs[record.id] = record
	blank()


func blank() -> void:
	quests.clear()
	flags = {}
	marks = {}
	reputation = {}
	regard = {}
	order.clear()
	read = {}
	tracked = ""
	for id in specs:
		var engine := QuestEngine.new()
		engine.setup(specs[id])
		engine.flags = flags
		engine.reputation = reputation
		quests[id] = engine
		for edge in specs[id].transitions:
			owners[edge.id] = id


func apply(id: String) -> bool:
	if not can(id):
		return false
	var quest: String = owners[id]
	var edge: Dictionary = quests[quest].transitions[id]
	for need in edge.get("cost",{}):
		if game.bag.count(need)<int(edge.cost[need]):
			return false
	if not quests[quest].advance(id,game.bag):
		game.notify("Pockets full")
		return false
	order.append(id)
	settle(edge)
	advertise(quest)
	moved.emit(quest,quests[quest].stage)
	fire("quest:"+edge.id)
	if finished(quest) and specs[quest].has("short"):
		fire("quest:"+specs[quest].short+"_done")
	return true


# What a step costs and gives beyond caps. A replayed save skips this: the bag was saved too.
func settle(edge: Dictionary) -> void:
	var swap := {}
	for id in edge.get("cost",{}):
		swap[id] = -int(edge.cost[id])
	for id in edge.get("items",{}):
		swap[id] = int(swap.get(id,0))+mini(int(edge["items"][id]),game.bag.limit(id)-game.bag.count(id))
	if swap:
		game.bag.exchange(swap)
	if int(edge.get("xp",0)):
		learn(int(edge.xp))


# New work is followed at once; finished work hands over to whatever is still open, the main line first.
func advertise(quest: String) -> void:
	var stage: String = quests[quest].stage
	if finished(quest):
		if tracked==quest:
			tracked = ""
	elif specs[quest].get("main",false) or tracked.is_empty() or not live(tracked):
		if objective(quest):
			tracked = quest
	if tracked.is_empty() or not live(tracked):
		for id in specs:
			if live(id):
				tracked = id
				break
	if stage!="locked" and objective(quest):
		game.news.quest(specs[quest].title,objective(guide(quest)),finished(quest))


func live(quest: String) -> bool:
	return not quest.is_empty() and not finished(quest) and quests[quest].stage not in ["locked","available"]


func objective(quest: String) -> String:
	return String(quests[quest].objectives[quests[quest].stage])


func stage_of(quest: String) -> Dictionary:
	for row in specs[quest].stages:
		if row.id==quests[quest].stage:
			return row
	return {}


# Something happened in the world. Every quest waiting for it moves, and so does whatever that unlocks.
func fire(event: String) -> void:
	fired.emit(event)
	for quest in specs:
		for id in quests[quest].transitions:
			var edge: Dictionary = quests[quest].transitions[id]
			if edge.get("event","")==event and can(id):
				apply(id)
				break


# The main line hands some legs to a side job. While it does, that job says what to do and where.
func guide(quest: String) -> String:
	if specs[quest].get("main",false) and stage_of(quest).get("at",[]).is_empty() and not finished(quest):
		for id in specs:
			if id.begins_with("act1_") and id!=quest and live(id) and stage_of(id).get("at",[]):
				return id
	return quest


# Where the tracked objective is. Places are fixed points or people.
func goals() -> Array:
	var found := []
	if tracked.is_empty() or not quests.has(tracked):
		return found
	for id in stage_of(guide(tracked)).get("at",[]):
		if id.ends_with("?"):
			continue
		var spot = locate(id)
		if spot!=null:
			found.append(spot)
	return found


func locate(id: String):
	var parts: PackedStringArray = id.split("!")
	if parts.size()>1 and has(parts[1]):
		return null
	id = parts[0]
	if game.people:
		var person = game.people.find(id)
		if person:
			return person.global_position+Vector3.UP*1.9
	if places.has(id):
		var row: Array = places[id].at
		var high: float = game.corridor.relief.grade(row[0]-game.corridor.position.x,row[2]-game.corridor.position.z) if absf(row[0])>60 or absf(row[2])>60 else 0.0
		return Vector3(row[0],row[1]+high,row[2])
	return null


func snapshot() -> Dictionary:
	return {"order":order.duplicate(),"marks":marks.keys(),"regard":regard.duplicate(),"read":read.keys(),"tracked":tracked}


# Replay the saved steps on a clean set. Returns false, changing nothing, when they do not follow.
func valid(data) -> bool:
	if data==null:
		return true
	if not SaveManager.exact(data,["order","marks","regard","read","tracked"]) or not data.order is Array or not data.marks is Array or not data.regard is Dictionary or not data.read is Array or not data.tracked is String:
		return false
	if data.order.size()>400 or data.marks.size()>400 or data.read.size()>200 or data.regard.size()>20:
		return false
	for list in [data.marks,data.read]:
		for item in list:
			if not item is String or item.length()>48:
				return false
	for who in data.regard:
		if not who is String or not SaveManager.integer(data.regard[who],-20,20):
			return false
	return replay(data,true)


func replay(data: Dictionary, trial: bool) -> bool:
	var kept := [quests.duplicate(),flags,marks,reputation,regard,order.duplicate(),read,tracked]
	blank()
	var scratch := InventoryState.new()
	scratch.catalog = game.bag.catalog
	for id in data.marks:
		marks[id] = true
	var ok := true
	for id in data.order:
		if not id is String or not can(id) or not quests[owners[id]].advance(id,scratch):
			ok = false
			break
		scratch.stock.clear()
		order.append(id)
	regard = data.regard.duplicate()
	for who in regard:
		regard[who] = int(regard[who])
	for id in data.read:
		read[id] = true
	tracked = data.tracked if quests.has(data.tracked) else ""
	if trial or not ok:
		quests = kept[0]
		flags = kept[1]
		marks = kept[2]
		reputation = kept[3]
		regard = kept[4]
		order = kept[5]
		read = kept[6]
		tracked = kept[7]
	return ok


func restore(data, history: Array) -> void:
	replay(data if data!=null else {"order":history,"marks":["old_save"],"regard":{},"read":[],"tracked":""},false)
	fired.emit("restored")
