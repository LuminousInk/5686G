class_name People
extends Node3D

# Everybody who is not an enemy: who is here now, where they stand, and what they say in passing.
var game
var cast := []
var looks := {}
var here := {}
var barks := {}
var raid := false
var told := {}
var pause := 0.0
var sweep := 0
# Whether the defenders on the wall may fire. Checks that count turret shots turn it off.
var armed := true
var hits := 0
# Review-only normal gameplay option while the new raid rules are tested.
var defenders
var authored_manifest


func _init(session) -> void:
	game = session
	name = "People"
	var book: Dictionary = game.data("story/cast")
	# The baked yard keeps its original Services stock until the complete
	# Claude archive can mount. Native capsule/ground survey verified these
	# four coherent route translations (117 samples) on that fallback only.
	cast = book.people.duplicate(true)
	if not YardMoves.ready():
		var opening_preview: bool = OS.has_feature("owner_opening_preview") or (DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_OWNER_OPENING_PREVIEW")=="1")
		var fallback := {"deacon":Vector2(-2.5,.5),"jo":Vector2(-3.,-3.),"ruth":Vector2(3.,-1.),"temple2":Vector2(-.5,0.)}
		# The four incoming full-pack gathering marks were moved with its relocated freight.
		# Keep the previously accepted main marks only where the baked Services is still present.
		var baked_marks := {"rider1":{"claude":[.6,19.6],"main":[-9.5,17]},"rider2":{"claude":[-8.,19.9],"main":[-11.5,18.5]},"rider4":{"claude":[1.6,21.],"main":[-10.5,16]},"temple1":{"claude":[5.0,18.5],"main":[7.0,18.5]}}
		for row:Dictionary in cast:
			preload("res://gameplay/yard_layout_legacy.gd").marks(row)
			if baked_marks.has(row.id):
				var pin: Dictionary = baked_marks[row.id]
				if row.spots.size()==1 and row.has("raid") and row.spots[0].at==pin.claude and row.raid.at==pin.claude:
					row.spots[0].at = pin.main.duplicate()
					row.raid.at = pin.main.duplicate()
				else:
					push_error("Unrecognized baked-yard cast mark: "+String(row.id))
			if not fallback.has(row.id):
				continue
			var d:Vector2 = fallback[row.id]
			var spots:Array = row.spots+([row.raid] if row.has("raid") else [])+([row.stand] if row.has("stand") else [])
			for spot:Dictionary in spots:
				spot.at = [float(spot.at[0])+d.x,float(spot.at[1])+d.y]
			# In the baked opening yard Services occupies Deacon's old third mark and raid post.
			# Use the already authored first patrol mark for the 6:40 only; other raids retain source roles.
			if opening_preview and game.get_parent() and game.get_parent().get_meta("campaign_opening",false) and row.id=="deacon" and row.spots.size()==3:
				row.opening_raid = row.raid.duplicate(true)
				row.opening_raid.at = row.spots[0].at.duplicate()
				row.spots.remove_at(2)
	cast.append_array(PlotCrew.settlers(game.data("buildings/crews").settlers))
	barks = book.barks
	if FileAccess.file_exists(game.content("characters/people.json")):
		looks = game.data("characters/people").people


func _ready() -> void:
	game.story.fired.connect(func(_event):
		refresh()
		for body in here.values():
			preload("res://story/person_job.gd").review(body))
	Squad.said.connect(shout)
	if OS.get_environment("LONESTAR_DEFENDER_LIFECYCLE")=="1":
		defenders=preload("res://story/defender_roster.gd").new()
		defenders.setup(game)
	var owner_manifest := OS.get_environment("LONESTAR_AUTHORED_PERSON_MANIFEST")
	if OS.has_feature("owner_preview") or not owner_manifest.is_empty():
		var loader = preload("res://story/person_authored_manifest.gd").new()
		var loaded: bool = loader.load_bundled_preview() if OS.has_feature("owner_preview") else loader.load_owner_file(owner_manifest)
		if loaded:
			authored_manifest = loader
	refresh.call_deferred()


func _exit_tree() -> void:
	if defenders:
		defenders.close()
		defenders=null


func find(id: String) -> Node3D:
	if game.watch!=null and is_instance_valid(game.watch.camp):
		var member = game.watch.camp.people.get(id)
		if is_instance_valid(member) and member.visible:
			return member
	if here.has(id):
		return here[id]
	if id=="envoy":
		for key in here:
			if key.begins_with("envoy_"):
				return here[key]
		return null
	var fixed := {"ticket":"Ticket","dealer":"Dealer"}
	return game.get_parent().get_node(fixed[id]) if fixed.has(id) else null


func wanted(row: Dictionary) -> bool:
	if game.watch!=null and game.convoy.day==1 and row.id in ConvoyState.CREW:
		return false # Camp actors own these exact six roles during the first night.
	if row.has("settler"):
		return game.plots.crew.hired(row.id)
	if row.has("faction") and not game.story.built(row.faction):
		return false
	return row.get("if",[]).all(game.story.has) and not row.get("unless",[]).any(game.story.has)


# Bring in whoever the story has room for, and let go of whoever it does not.
func refresh() -> void:
	for row in cast:
		# People may already have created classic Pilar before Watch exists.
		# Re-evaluate only the same existing Day2 actor, never recreate its body/role.
		if row.id=="pilar" and here.has(row.id) and wanted(row) and preload("res://private_preview/owner_original_pilar.gd").requested(game,row) and not here[row.id].owner_original_pilar_active:
			var existing=here[row.id]
			if authored_manifest!=null or not existing.prepare_existing_owner_original_pilar(looks.get(row.look,{})) or not existing.install_owner_original_pilar():
				push_error("OWNER_ORIGINAL_PILAR_HOLD existing exact selected original appearance or competing presentation")
				get_tree().quit(2)
				return
		if row.id=="vance" and here.has(row.id) and wanted(row) and preload("res://private_preview/owner_original_vance.gd").requested(game,row) and not here[row.id].owner_original_vance_active:
			var existing=here[row.id]
			if authored_manifest!=null or not existing.prepare_existing_owner_original_vance(looks.get(row.look,{})) or not existing.install_owner_original_vance():
				push_error("OWNER_ORIGINAL_VANCE_HOLD existing exact selected original appearance or competing presentation")
				get_tree().quit(2)
				return
		if wanted(row)==here.has(row.id):
			continue
		if here.has(row.id):
			if here[row.id].busy:
				continue
			if defenders:
				defenders.restore(here[row.id])
			# The outgoing Day1 classic Pilar may still own a physics body until queue_free flushes.
			# Retire its collision before the signed Day2 replacement runs ordinary ground().
			if row.id=="pilar" and row.get("look","")=="reyes" and ProjectSettings.get_setting("application/config/owner_private_original_legacy_civilians",false)==true:
				here[row.id].collision_layer = 0
			if row.id=="vance" and row.get("look","")=="vance" and ProjectSettings.get_setting("application/config/owner_private_original_legacy_vance",false)==true:
				here[row.id].collision_layer = 0
			here[row.id].queue_free()
			here.erase(row.id)
			continue
		var body := Person.new()
		body.setup(game,row,looks.get(row.look,{}))
		add_child(body)
		if body.owner_original_pilar_pending:
			if authored_manifest!=null or not body.install_owner_original_pilar():
				push_error("OWNER_ORIGINAL_PILAR_HOLD exact selected original appearance or competing authored presentation")
				get_tree().quit(2)
				return
		if body.owner_original_vance_pending:
			if authored_manifest!=null or not body.install_owner_original_vance():
				push_error("OWNER_ORIGINAL_VANCE_HOLD exact selected original appearance or competing authored presentation")
				get_tree().quit(2)
				return
		if absf(body.position.x)>60 or absf(body.position.z)>60:
			body.position.y = game.corridor.relief.deck(body.position.x-game.corridor.position.x,body.position.z-game.corridor.position.z)+1
		here[row.id] = body
		body.ground.call_deferred()
		if authored_manifest:
			authored_manifest.mount.call_deferred(body)


func person_name(id: String) -> String:
	if game.watch!=null and id in ConvoyState.CREW:
		return ConvoyState.CREW[id].name
	if here.has(id):
		return here[id].spec.name
	return {"ticket":"The Quartermaster","dealer":"the Dealer"}.get(id,id.capitalize())


# The most particular thing they could say right now.
func line_for(id: String, moment: String) -> String:
	var rows: Array = barks.get(id,{}).get(moment,[])
	var fit := []
	var best := 0
	for row in rows:
		var needs: Array = row.get("if",[]) if row is Dictionary else []
		var bars: Array = row.get("unless",[]) if row is Dictionary else []
		if needs.all(game.story.has) and not bars.any(game.story.has) and needs.size()>=best:
			if needs.size()>best:
				fit.clear()
				best = needs.size()
			fit.append(row.say if row is Dictionary else row)
	# Not the same thing twice running, when there is something else to say.
	if fit.size()>1:
		fit.erase(told.get(id,""))
	told[id] = fit.pick_random() if fit else ""
	return told[id]


func greet(body: Person) -> void:
	if pause>0 or game.modal or game.yard.defense.active or game.car.driving:
		return
	var text := line_for(body.spec.id,"near")
	# On the job they talk about the job, half the time when they have anything else to say.
	if body.duty and (text.is_empty() or randf()<.5):
		text = game.plots.crew.remark(body.spec.id)
	if text:
		pause = 5
		game.news.say(String(body.spec.name),text)
		if not body.walking and body.life and body.life.has_animation("wave") and randf()<.4:
			body.play("wave")


# What the other side yells. Only the ones with words, only near enough to hear, and never all at once.
func shout(actor: Node3D, kind: String) -> void:
	if pause>0 or not is_inside_tree() or not is_instance_valid(actor) or game.modal or actor.global_position.distance_to(game.player.global_position)>45:
		return
	var id := String(actor.get_meta("enemy",""))
	var text := line_for("enemy_raider" if id.begins_with("raider") else "enemy_mutant" if id in Creatures.HORDE else "",kind)
	if text:
		pause = 6
		game.news.say("Raider" if id.begins_with("raider") else String(game.enemies[id].name),text)


func _physics_process(delta: float) -> void:
	pause = maxf(0,pause-delta)
	sweep += 1
	if sweep%30==0:
		# Buildings come and go without a story event.
		refresh()
	var now: bool = game.yard.defense.active
	if now!=raid:
		raid = now
		for body in here.values():
			if absf(body.global_position.x)<60 and absf(body.global_position.z)<70:
				body.alarm(raid)
	if defenders:
		defenders.update(raid,armed,here.values())
