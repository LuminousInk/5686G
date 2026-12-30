class_name PlotGuards
extends Node3D

# Garrison figures and plot turrets. They hold a post, never leave it, and hostiles do not target them.
# Borrowed figures until each faction has its own in res://archive/plots/guards.
const LOOKS := {"brotherhood":"people/soldier_a.glb","rangers":"people/soldier_b.glb","rose":"people/soldier_c.glb","ledger":"people/town_f.glb"}
const ROBOT := "res://archive/robots/Enemy_QuadShell.gltf"
# Ticks from raising the rifle to the shot in the borrowed clip.
const AIM := 24
# Metres inside which a guard does not miss.
const SURE := 14.0
const RIFLE := "res://archive/weapon/ember.glb"
# From the wrist to the middle of the rifle, in the figure's own space.
const GRIP := Vector3(.03,.03,-.18)
const Rig = preload("res://actors/humanoid.gd")
var game
var rows := []


func clear() -> void:
	for row in rows:
		row.body.queue_free()
	rows.clear()


# Posts paid for, whether or not the lights are on or the wall is up this minute.
func posted(plots) -> int:
	var paid := 0
	for i in plots.sites.size():
		if plots.sites[i].building:
			paid += int(plots.level(i).guards.get("count",0))
	return maxi(paid,rows.size())


# Posts are shared by every garrison in plot order, so nobody stands inside anybody.
# Who was posted last, by plot.
var roster := []


func post(plots) -> void:
	# A flicker of the lights in the middle of a raid is no reason to stand everybody up afresh.
	var now := range(plots.sites.size()).map(func(i): return [plots.sites[i].building,plots.sites[i].tier,plots.tier(i).is_empty()])
	if now==roster and rows and plots.game.yard.defense.active:
		return
	clear()
	roster = now
	var used := 0
	# The wall first, by the gates; the ground when nobody can get up there.
	var stands := []
	for i in plots.sites.size():
		if plots.sites[i].building=="battlement":
			stands += PlotWall.posts(plots.plan.plots[i])
	stands.sort_custom(func(a,b): return minf(absf(a.x),absf(a.z))<minf(absf(b.x),absf(b.z))-.01)
	for spot in plots.plan.posts:
		stands.append(Vector3(spot[0],0,spot[1]))
	for row in YardNests.settle(self,plots):
		rows.append(figure("rangers",row[2],row[1],plots.plan.factions.rangers,row[0]))
	for i in plots.sites.size():
		var tier: Dictionary = plots.tier(i)
		if tier.is_empty() or tier.guards.is_empty():
			continue
		var spec: Dictionary = plots.catalog[plots.sites[i].building]
		for n in int(tier.guards.count):
			var at: Vector3
			if plots.plan.plots[i].size=="wall":
				at = PlotWall.frames(plots.plan.plots[i])[0]*Vector3(PlotWall.gate(plots.plan.plots[i])*1.9,PlotWall.top(plots.plan.plots[i]),0)
			else:
				if used>=stands.size():
					break
				at = stands[used]
				used += 1
			rows.append(figure(spec.faction,tier.guards,at,plots.plan.factions[spec.faction],i))


func figure(faction: String, guard: Dictionary, at: Vector3, colours: Dictionary, plot: int) -> Dictionary:
	var body := Node3D.new()
	body.position = at
	add_child(body)
	var turret: bool = guard.has("turret")
	var model: Node3D
	if turret:
		model = Visuals.mount(body,{"mesh_path":"res://archive/build/auto_turret.gltf"})
	else:
		model = Visuals.mount(body,{"mesh_path":PlotBuild.ART+"guards/%s.glb" % faction})
		if not model and faction=="wattz":
			model = Visuals.mount(body,{"mesh_path":ROBOT})
			if model:
				# Narrow enough to share the walk with the player.
				model.scale = Vector3.ONE*.72
		if not model:
			model = Visuals.mount(body,{"mesh_path":"res://archive/"+LOOKS.get(faction,"characters/raider.gltf")})
	if not model:
		PlotBuild.part(body,[1,"cyl",0,0,0,.5,1.75 if not turret else 1.0,.5,0,"main"],colours)
	var glare: Node3D = Rig.barrel_flash()
	if turret:
		glare.position = Vector3(0,.85,.75)
	body.add_child(glare)
	var held := not turret and arm(model)
	Rig.animate(body,"aim" if held else "idle")
	if held:
		glare.position = Vector3(-.13,1.44,1.12)
	body.rotation.y = atan2(at.x,at.z)
	return {"body":body,"guard":guard,"wait":0,"dark":0,"fuse":-1,"target":null,"flash":glare,"high":.95 if turret else 1.5,"turret":turret,"plot":plot,"out":true}


# A rifle in the right hand, set once against the aiming pose so it follows the hand from there.
static func arm(model: Node3D) -> bool:
	if not model or not ResourceLoader.exists(RIFLE,"PackedScene"):
		return false
	var bones := model.find_children("*","Skeleton3D",true,false)
	var players := model.find_children("*","AnimationPlayer",true,false)
	if bones.is_empty() or players.is_empty() or not players[0].has_animation("aim") or bones[0].find_bone("RightHand")<0:
		return false
	var sk: Skeleton3D = bones[0]
	players[0].play("aim")
	players[0].advance(0)
	var hand := sk.get_bone_global_pose(sk.find_bone("RightHand"))
	var hook := BoneAttachment3D.new()
	sk.add_child(hook)
	hook.bone_name = "RightHand"
	var gun: Node3D = (load(RIFLE) as PackedScene).instantiate()
	hook.add_child(gun)
	gun.transform = hand.affine_inverse()*Transform3D(Basis(Vector3.UP,PI),hand.origin+GRIP)
	return true


# A garrison with no roof or no power stands down at once; the rest keep their posts.
func leave(plots_out: Array) -> void:
	for row in rows.filter(func(row): return row.plot in plots_out):
		row.body.queue_free()
		rows.erase(row)


# Hired guns are paid when the raid starts. Unpaid ones stay in.
func muster(plots) -> void:
	for i in plots.sites.size():
		var tier: Dictionary = plots.tier(i)
		if tier.is_empty() or tier.guards.is_empty() or int(tier.guards.wage)==0:
			continue
		var paid: bool = game.bag.exchange({"caps":-int(tier.guards.wage)})
		if not paid:
			game.notify("%s want %d caps" % [plots.catalog[plots.sites[i].building].name,tier.guards.wage])
		for row in rows:
			if row.plot==i:
				row.out = paid
				row.body.visible = paid


func dismiss() -> void:
	for row in rows:
		row.out = true
		row.body.show()
		row.flash.hide()


func fight(attackers: Array) -> void:
	for row in rows:
		row.wait = maxi(0,row.wait-1)
		row.dark = maxi(0,row.dark-1)
		if row.dark==0:
			row.flash.hide()
		if row.fuse>0:
			row.fuse -= 1
			if row.fuse==0:
				shoot(row)
		if not row.out or row.wait>0:
			continue
		row.target = nearest(row,attackers)
		if not row.target:
			row.wait = 8
			continue
		var way: Vector3 = row.target.position-row.body.position
		row.body.rotation.y = atan2(way.x,way.z)
		row.wait = int(row.guard.ticks)
		if row.turret:
			shoot(row)
		else:
			row.wait = maxi(row.wait,AIM+4)
			row.fuse = AIM
			Rig.animate(row.body,"attack",true)


func nearest(row: Dictionary, attackers: Array) -> CharacterBody3D:
	var eye: Vector3 = row.body.position+Vector3.UP*row.high
	var best: float = row.guard.range+(game.progress.bonus("turret_range") if row.turret else 0)
	var clear := best
	var found: CharacterBody3D
	for enemy in attackers:
		if not is_instance_valid(enemy) or not game.targets.has(enemy) or not enemy.visible:
			continue
		var chest := Creatures.middle(enemy)
		if eye.distance_to(chest)<minf(best,Weather.reach(clear,enemy.position)) and game.ray(eye,chest,[game.player.get_rid()]).get("collider")==enemy:
			best = eye.distance_to(chest)
			found = enemy
	return found


# The gate gun's own flash, report and tracer.
static func gunfire(game, barrel: Node3D, to: Vector3) -> void:
	if not barrel.has_meta("glare"):
		var made: Node3D = Rig.barrel_flash()
		barrel.add_child(made)
		made.position = Vector3(0,.05,-.9)
		barrel.set_meta("glare",made)
	var glare: Node3D = barrel.get_meta("glare")
	glare.show()
	var fade := glare.create_tween()
	fade.tween_interval(.05)
	fade.tween_callback(glare.hide)
	game.audio.spatial("combat.enemy_shot",glare.global_position)
	trace(game,glare.global_position,to)


static func trace(game, from: Vector3, to: Vector3, kind := "blood") -> void:
	game.armory.vfx.shoot(from,to,to.direction_to(from),kind,false,Color("ffcf7a"),150)


func shoot(row: Dictionary) -> void:
	row.fuse = -1
	if not is_instance_valid(row.target) or not game.targets.has(row.target):
		return
	row.flash.show()
	row.dark = 4
	game.audio.spatial("combat.enemy_shot",row.flash.global_position)
	var chest := Creatures.middle(row.target)
	# Sure up close, hopeful at the far end of the lane.
	var far: float = row.body.position.distance_to(row.target.position)
	if not row.turret and randf()<clampf((far-SURE)/60,0,.6):
		trace(game,row.flash.global_position,chest+Vector3(randf_range(-1,1),randf_range(-.6,1),randf_range(-1,1)),"")
		return
	trace(game,row.flash.global_position,chest)
	game.hurt(row.target,int(row.guard.damage)+(game.progress.bonus("turret") if row.turret else 0))
