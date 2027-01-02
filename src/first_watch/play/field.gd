extends RefCounted

const Posts = preload("res://first_watch/story/posts.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Crew = ConvoyState.CREW
var w
var game
var note
var choice := ""


func setup(parent) -> void:
	w = parent
	game = w.game
	note = w.note
	note.command.connect(decide)


func target() -> String:
	if w.busy() or game.car.driving or game.hp<=0:
		return ""
	var eye: Camera3D = game.player.camera
	return w.camp.target(eye.global_position,-eye.global_basis.z,not game.convoy.active())


func use() -> bool:
	var id := target()
	if not id:
		return false
	if game.yard.defense.active:
		w.notice("Clear the yard first.")
		return true
	if not game.convoy.active():
		w.opening.report()
	elif id in Crew:
		if game.convoy.first_night():
			w.chat.open(w,id)
		else:
			game.conversation.start(id,w.camp.people[id])
	elif id in Posts.FINDS:
		take(id)
	elif id in Posts.JOBS:
		project(id)
	elif id=="fire":
		show_fire()
	elif id=="chair":
		remember()
	return true


# Snapshot only an explicit unfinished work order whose actual current
# ledger quote is not yet ready. A receipt may acknowledge the transition,
# never complete the order, grant a bonus or create a second cue.
func tracked_unready_work() -> String:
	var id: String = game.convoy.tracked
	if id in ConvoyState.COSTS and id not in game.convoy.fixed and not w.ledger.requirement(id).is_empty():
		return id
	return ""


func work_ready_receipt(previous: String) -> String:
	if not previous.is_empty() and previous==game.convoy.tracked and previous not in game.convoy.fixed and w.ledger.requirement(previous).is_empty():
		return "Randy's parts ready" if previous=="randy" else Posts.label(previous)+" ready"
	return ""


func take(id: String) -> void:
	var waiting := tracked_unready_work()
	if not w.ledger.take(id):
		w.notice("No room for the full load.")
		return
	if id=="locker":
		game.looted.locker = true
	w.camp.shop.sync(game.convoy)
	w.camp.shop.respond(id)
	w.cue("salvage")
	var receipt := CampLedger.describe(ConvoyState.FINDS[id],true)
	var ready := work_ready_receipt(waiting)
	if not ready.is_empty():
		receipt += "   /   "+ready
	elif ConvoyState.FINDS[id].has("circuitry") and not w.ledger.requirement("randy"):
		receipt += "   /   Randy's parts ready"
	w.notice(receipt)
	w.checkpoint()


func project(id: String) -> void:
	if id not in Posts.JOBS:
		return
	w.freeze()
	choice = id
	var need: String = w.ledger.requirement(id)
	var data := "Cost    "+CampLedger.describe(w.ledger.cost_for(id))
	var aid: Dictionary = w.ledger.aid_savings(id)
	if not aid.is_empty() and id not in game.convoy.fixed:
		data += "\nFaction aid: saves "+CampLedger.describe(aid)
	var options := {}
	if not need:
		options.fix = Posts.JOBS[id][1]
	else:
		data += "\n"+need
		var post := Posts.nearest(id,w.ledger,game.player.global_position,w.camp)
		if post:
			options["track:"+post] = "Show me the "+Posts.label(post).to_lower()
		elif game.convoy.day==1:
			options["track:ticket"] = "Find Mara to trade"
		else:
			options["track:fire"] = "Find the supply store at the fire"
	if id in ["shelter","still"]:
		data += "\nYard power free    %d" % game.plots.power.spare()
	options.back = "Leave"
	note.open("project","Work order   /   Brazos Boneyard",Posts.JOBS[id][0],Posts.JOBS[id][2],data,options)


func fix(id: String, delegated_by := "") -> void:
	# The actual appointed deputy and matching commission are captured by
	# the accepted dialogue. Only use the attribution for that real job.
	var deputy: String = str(game.convoy.profile.get("deputy",""))
	var credited: bool = delegated_by==deputy and {"deacon":"defense","pilar":"truck"}.get(deputy,"")==id and game.convoy.first_night()
	# Capture the real work order position before completion moves or hides the station.
	var work_site: Variant = w.camp.aim_at(id) if w.camp.posts.has(id) else null
	if not w.ledger.complete(id):
		project(id)
		return
	w.camp.sync(game.convoy)
	w.camp.shop.respond(id,work_site)
	if id=="randy":
		game.story.reconcile_convoy_randy()
	w.cue("repair" if id in ["truck","pickup","outrider","randy","reactor"] else "build",work_site)
	if id=="randy":
		w.notice("Randy awake   /   -%d circuitry   /   Reactor unlocked" % ConvoyState.COSTS[id].circuitry)
	else:
		var title := Posts.label(id)+" ready"
		if credited:
			title = Crew[deputy].name+" finished: "+Posts.label(id)
		w.notice(title+("   /   Parked in the east bay" if id=="truck" else ""))
	w.back_out()
	w.checkpoint()


func remember() -> void:
	w.freeze()
	if game.convoy.memorial:
		note.open("chair","Captain’s bench","One for the road",
			"The bullet’s still in the cup. The spoon knocks against it when a train of wind comes through the shed.","",{"back":"Sit a little longer"})
		return
	note.open("chair","Captain’s bench","One for the road",
		"She’d tap this cup against the door twice before she climbed in. One for luck, one to wake the driver. You still have the bullet Vance pulled out.",
		"",{"remember":"Leave the bullet in her cup","back":"Keep it"})


func trade(message := "", first := "", detail := "") -> void:
	w.freeze()
	# Extra route lot gets its own existing compact dispatch, not a ninth
	# row on small landscape screens. Browsing opens the original seven lots.
	if w.ledger.faction_lot_ready() and (first.is_empty() or first=="buy:"+CampLedger.ROUTE_LOT):
		var route_price: Dictionary = w.ledger.quote(CampLedger.ROUTE_LOT)
		var caps: int = -route_price.caps
		route_price.erase("caps")
		var offer := {}
		offer["buy:"+CampLedger.ROUTE_LOT] = "Buy lot@%d caps" % caps
		offer.ordinary_supplies = "Browse regular supplies"
		offer.back = "Done"
		var copy: String = message if message else "Your visited route opened a paid supply line. " + CampLedger.describe(route_price)
		var balance := "%d caps held" % game.bag.count("caps")
		if not detail.is_empty():
			balance += "   /   "+detail
		note.open("trade","Quartermaster    /    Faction supply",w.ledger.faction_lot_label(),copy,balance,offer,first)
		return
	var options := {}
	for id in CampLedger.TRADES:
		var price: Dictionary = w.ledger.quote(id)
		var caps: int = -price.caps
		price.erase("caps")
		options["buy:"+id] = "%s@%d caps    /    %d held" % [CampLedger.describe(price),caps,w.ledger.count(id)]
	options.back = "Done"
	var text := message if message else "One lot per press. The crew shares the supplies."
	note.open("trade","Quartermaster    /    Yard store","%d caps" % game.bag.count("caps"),text,detail,options,first)

# Explain a refused whole lot from the exact same quoted deltas the ledger
# validates. Never alter counts, charge a partial lot or play a success cue.
func trade_shortage(price: Dictionary) -> String:
	var caps_short := maxi(0,-int(price.get("caps",0))-game.bag.count("caps"))
	if caps_short>0:
		return "Need %d more caps" % caps_short
	var overflow := {}
	for item: String in price:
		if int(price[item])<=0:
			continue
		var room: int = 0
		if item=="fuel":
			room=999-game.convoy.fuel
		elif game.bag.catalog.has(item):
			room=game.bag.limit(item)-game.bag.count(item)
		else:
			continue
		var extra := int(price[item])-maxi(0,room)
		if extra>0:
			overflow[item]=extra
	return "Need room: "+CampLedger.describe(overflow) if not overflow.is_empty() else ""


func _buy(id: String) -> void:
	var price: Dictionary = w.ledger.quote(id)
	if price.is_empty():
		trade("That supply line isn't available.")
		return
	var waiting := tracked_unready_work()
	if w.ledger.buy(id):
		w.cue("trade")
		w.checkpoint()
		trade(CampLedger.describe(price,true),"buy:"+id,work_ready_receipt(waiting))
	else:
		var broke: bool = game.bag.count("caps") < -price.caps
		trade("Not enough caps." if broke else "No room for that lot.","buy:"+id,trade_shortage(price))


# The selected crew's own clue gets a return-to-camp response. Nothing is
# recorded until the player explicitly chooses a useful next action at the fire.
const HOMECOMING := {
	"ticket":"Mara: A price crossed out on that sleeve. Somebody knew our ledger. Let's use the Stockyards materials on the pickup while we keep asking who wrote our names.",
	"vance":"Vance: Five vials, same spelling mistake. Whoever made that list had our blood records. Use the mission's help for clean water; don't let the trail end there.",
	"pilar":"Pilar: That tow hook matches our chain. I want a rig I can trust before we go north again. Use the Comanche spares on the outrider; the chop shops still have questions to answer.",
	"deacon":"Deacon: A dead Ranger's badge got us through the bridge. That's a name worth saving. Their material aid belongs on the barricade before the next watch.",
	"lyle":"Lyle: That punch card had my name and an eighty-year-old shift. I don't like it. Wattz components can help No. 6, but the signal is still worth following.",
	"nettie":"Nettie: That basil seed came with a map of the water pipes. Somebody's growing things out there. Eden's help should keep a roof over our seven while we find out who."
}


func homecoming_due() -> bool:
	var state: ConvoyState = game.convoy
	return state.active() and state.day>1 and state.visited and HOMECOMING.has(state.route) and not game.story.has("first_watch_homecoming_"+state.route)


func homecoming() -> void:
	if not homecoming_due():
		show_fire()
		return
	var route: String = game.convoy.route
	var options := {}
	var id: String = w.ledger.supported_job()
	if not id.is_empty() and id not in game.convoy.fixed:
		options.homecoming_aid = "Track "+Posts.label(id)
	options.homecoming_trade = "View "+w.ledger.faction_lot_label()
	options.homecoming_record = "Keep the report and continue"
	options.back = "Later"
	w.freeze()
	var sponsor: String = Crew[route].name
	note.open("homecoming","Campfire    /    "+sponsor,Cast.CLAIMS[route][0],HOMECOMING[route],Cast.CLAIMS[route][1],options)


func accept_homecoming(action: String) -> void:
	if note.origin!="homecoming" or not homecoming_due():
		return
	var job: String = w.ledger.supported_job()
	if action=="homecoming_aid" and (job.is_empty() or job in game.convoy.fixed):
		homecoming()
		return
	if not action in ["homecoming_aid","homecoming_trade","homecoming_record"]:
		return
	# Only an explicit real return interaction acknowledges the report.
	if game.story.mark("first_watch_homecoming_"+game.convoy.route):
		# A real one-time report enters the record. The existing original
		# paper/log cue distinguishes this from a completed physical build.
		w.cue("log")
	if action=="homecoming_aid":
		game.convoy.tracked = job
		w.notice("Tracking   /   "+Posts.label(job))
	w.checkpoint()
	if action=="homecoming_trade":
		trade()
	else:
		w.back_out()


func show_fire() -> void:
	w.freeze()
	var state: ConvoyState = game.convoy
	var options := {}
	var copy := "Ask a companion where to go, then mark one route. The other leads remain in your log."
	var name_tag := "Where do we go?"
	var summary := "%d water    /    %d food    /    7 people" % [w.ledger.count("water"),w.ledger.count("food")]
	if state.route:
		name_tag = Cast.CLAIMS[state.route][1]
		var haul: Dictionary = w.ledger.haul()
		summary += "\nRun     "+(CampLedger.describe(haul) if haul else "Repair the truck for another run")
		copy = "Rations cost 7 water and 7 food at dawn. Choose when to end the night."
		if "still" in state.fixed:
			copy += " The still refills our water."
		options.sleep = "Review the next watch"
	if state.first_night():
		if game.director.first_watch_defense_due():
			var barricade: String = "Barricade built" if "defense" in state.fixed else "Barricade materials ready" if w.ledger.requirement("defense").is_empty() else "Barricade incomplete"
			copy += "\n3 ghouls at the gate. %s; %d loaded. Fight now or defer until dawn." % [barricade,game.rounds]
			options.defend = "Defend the gate (3 ghouls)"
		elif game.story.has("raid_prologue"):
			copy += "\nGate clear. Talk to Deacon, repair equipment or end the watch when you’re ready."
		options.routes = "See all leads    /    %d of 6 heard" % state.heard.size()
	if homecoming_due():
		options.homecoming = "Report to "+String(Crew[state.route].name)
	if state.day>1 and state.visited:
		options.routes = "Explore the other faction leads"
	options.trade = "Trade supplies"
	options.back = "Keep exploring"
	note.open("fire","Campfire    /    Day %d" % state.day,name_tag,copy,summary,options)


func night() -> void:
	var state: ConvoyState = game.convoy
	if not state.route:
		return
	var need: Dictionary = w.ledger.shortage()
	var diff: Dictionary = w.ledger.forecast()
	var summary := "Water    %d to %d    /    Food    %d to %d" % [game.bag.count("water"),game.bag.count("water")+diff.water,
		game.bag.count("food"),game.bag.count("food")+diff.food]
	var copy := "The supply crew leaves before dawn. Everyone eats and drinks when they get back." if not w.ledger.haul().is_empty() else "The truck needs repair. No supplies will arrive. Everyone eats and drinks at dawn."
	var title := "Dawn of day %d" % (state.day+1)
	if state.day==1:
		copy = "Dawn locks the route (%d/6 leads heard). " % state.heard.size()
		if game.director.first_watch_defense_due():
			copy += "Gate: 3 ghouls still due. "
		elif game.story.has("raid_prologue"):
			copy += "Gate cleared. "
		# The existing first dawn forecasts the signed first lot even without
		# the truck. Later supply runs genuinely require the truck repair.
		copy += "Truck ready for later runs." if "truck" in state.fixed else "Repair the truck for later supply runs."
	if state.day==3:
		copy = "Deacon saw Ironhide scouts at the gate. "+("Your barricade will hold them off." if "defense" in state.fixed else "If you rest without a barricade you’ll face them at dawn.")
	if need:
		title = "The convoy won’t survive"
		copy = "You’ll be short "+CampLedger.describe(need)+" at dawn. Find supplies or change your plans. Going ahead ends this run."
		var alternate: String = w.ledger.survival_lead()
		if not alternate.is_empty():
			copy = "Short "+CampLedger.describe(need)+" at dawn. Forecast: "+String(Cast.CLAIMS[alternate][1])+" covers both. Review plans or end this run."
	var action := "End this run" if need else "Stand watch until dawn"
	var options := {"back":"Review plans" if state.first_night() else "Keep exploring","dawn":action}
	# Optional real work-order bearings only. The ordinary explicit dawn
	# and fatal-shortage actions stay exactly as before; building remains
	# a separate physical, paid interaction at the actual camp site.
	if state.first_night() and need.is_empty():
		if game.director.first_watch_defense_due() and w.camp.usable("defense"):
			options["track:defense"] = "Mark barricade site (optional)"
		if w.camp.usable("truck"):
			options["track:truck"] = "Mark truck repair"
	note.open("rest","Campfire    /    "+Cast.CLAIMS[state.route][1],title,copy,summary,options,"back",not need.is_empty())


func dawn() -> void:
	if w.ledger.shortage():
		game.hp = 0
		w.game_over("The convoy ran out of "+("water." if "water" in w.ledger.shortage() else "food."))
		return
	var supplied: bool = not w.ledger.haul().is_empty()
	if not w.ledger.advance():
		w.notice("The convoy couldn’t leave.")
		w.back_out()
		return
	var state: ConvoyState = game.convoy
	state.tracked = ""
	if "shelter" in state.fixed:
		game.hp = mini(game.hp+20,game.progress.max_hp())
	w.camp.sync(state)
	game.story.reconcile_convoy_randy()
	game.director.hours.now.clear()
	game.director.hours._process(0.)
	game.news.hush()
	w.back_out()
	w.cue("dawn")
	var scout := state.day==4 and not "defense" in state.fixed
	if scout:
		game.story.mark("watch_scouts")
		w.notice("Ironhides at the front gate")
		scouts()
	else:
		var detail := "Supply run complete" if supplied else "No supply run. Repair the truck."
		w.notice("The barricade held." if state.day==4 else "Day %d    /    %s" % [state.day,detail])
		w.checkpoint()
	w.overlay.appear(8.)


func scouts() -> void:
	var line := [{"enemy_id":"heavy","count":1},{"enemy_id":"skitter","count":2,"delay":.6}]
	if game.yard.defense.start_custom(line,["Front gate"],"Ironhide scouts",false):
		game.director.fighting = true
		game.director.label = "watch_scouts_clear"
	else:
		game.director.later(.5,scouts)


func decide(id: String) -> void:
	if id=="back":
		# On the first night, reconsider the existing plan before leaving the fire.
		if note.origin=="rest" and game.convoy.first_night():
			show_fire()
		else:
			w.back_out()
		return
	if not id in note.actions:
		return
	if id=="homecoming" and note.origin=="fire":
		homecoming()
		return
	if id.begins_with("homecoming_") and note.origin=="homecoming":
		accept_homecoming(id)
		return
	if id=="ordinary_supplies" and note.origin=="trade":
		trade("","buy:fuel")
		return
	if id.begins_with("track:"):
		game.convoy.tracked = id.get_slice(":",1)
		w.notice("Tracking   /   "+Posts.label(game.convoy.tracked))
		w.back_out()
		return
	if id.begins_with("buy:"):
		_buy(id.get_slice(":",1))
		return
	match id:
		"fix": fix(choice)
		"sleep": night()
		"defend":
			# Close the dispatch before the normal bell's readiness check.
			w.back_out()
			if not game.director.ring():
				w.notice("Gate watch not ready. Keep your weapon loaded and stay in the yard.")
		"dawn": dawn()
		"trade": trade()
		"routes": w.open_record(1)
		"remember":
			game.convoy.memorial = true
			w.cue("cup")
			w.back_out()
			w.checkpoint()
