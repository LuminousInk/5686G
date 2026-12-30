class_name ShedDoor
extends Node3D

# The two steel leaves of Shed 9. Shut unless somebody has just slid them back, and shut again once he has wandered
# off. The Horde has to beat them in to reach the tanker, and what it drinks in there makes it bigger.
const LEAF := 2.6
const SHUT := [-1.275,1.275]
const BACK := [-3.88,3.88]
const FRONT := YardShop.DEEP*.5+.34
# Ticks one pair of fists needs.
const HOLD := 1500
# How far the last one out has to go before they roll shut.
const AWAY := 17.0
const WORN := .0
const GROWN := 1.34
const FURY := 1.5
var game
var leaves: Array[StaticBody3D] = []
var opened := false
var broken := false
var hold := HOLD
var slide: Tween
var told := 0


static func hang(body: Node3D, session, paint: Dictionary) -> void:
	var door := ShedDoor.new()
	door.name = "ShedDoor"
	door.game = session
	door.add_to_group("shed_door")
	body.add_child(door)
	for i in 2:
		var leaf := StaticBody3D.new()
		leaf.position = Vector3(SHUT[i],.1,FRONT)
		leaf.set_meta("shed_door",true)
		door.add_child(leaf)
		# Railway green, forty years of sun on it.
		var coat := paint.duplicate()
		coat.main = "7f8f74"
		var kit := BuildWorks.new(coat,"shed_leaf_%d" % i,1)
		draw(kit,1.05 if i==0 else -1.05)
		YardShop.mount(leaf,kit,coat)
		scar(leaf,WORN)
		door.leaves.append(leaf)


static func of(session) -> ShedDoor:
	return session.get_tree().get_first_node_in_group("shed_door")


# Riveted steel hanging from the rail over the doorway.
static func draw(kit: BuildWorks, grip: float) -> void:
	var tall := YardShop.TALL
	kit.box("main",0,0,0,LEAF,tall+.05,.07)
	for i in 4:
		kit.box("rust",-1.24+i*.827,0,.05,.12,tall+.05,.04)
	for y: float in [.02,1.65,3.3,tall-.09]:
		kit.box("rust",0,y,.06,LEAF,.12,.05)
	kit.beam("rust",Vector3(-1.2,.12,.075),Vector3(1.2,1.66,.075),.09,.03)
	kit.beam("rust",Vector3(-1.2,1.78,.075),Vector3(1.2,3.3,.075),.09,.03)
	for i in 4:
		for y: float in [.08,1.71,3.36,tall-.03]:
			kit.ball("iron",Vector3(-1.24+i*.827,y,.095),Vector3(.06,.06,.04),0,3,6)
	for side: float in [-.9,.9]:
		kit.box("iron",side,tall-.05,.02,.12,.34,.05)
		kit.tube("iron",Vector3(side,tall+.2,-.02),Vector3(side,tall+.2,.1),.1,-1,10)
	kit.tube("iron",Vector3(grip,1.2,.14),Vector3(grip,1.7,.14),.025,-1,6)


func _ready() -> void:
	# The yard is mapped for walking first, so the way in stays on the map and the steel is only steel.
	for i in 6:
		await get_tree().physics_frame
	for leaf in leaves:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(LEAF,YardShop.TALL,.16)
		shape.position.y = YardShop.TALL*.5
		leaf.add_child(shape)


func _physics_process(_delta: float) -> void:
	if opened and not broken and Engine.get_physics_frames()%30==0 and game.player.global_position.distance_to(global_position)>AWAY:
		roll(false)


func hint() -> String:
	return "" if broken else "Close Shed 9" if opened else "Open Shed 9"


func use() -> bool:
	if broken:
		return false
	roll(not opened)
	return true


func roll(wide: bool) -> void:
	opened = wide
	game.sounds.at("steel",to_global(Vector3(0,2,FRONT)),-2,.6)
	if slide:
		slide.kill()
	slide = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for i in 2:
		slide.tween_property(leaves[i],"position:x",(BACK if wide else SHUT)[i],1.5+i*.2)


func shut() -> bool:
	return not opened and not broken


# Standing in front of steel, wanting something on the other side of it.
func bars(enemy: CharacterBody3D) -> bool:
	if not shut():
		return false
	var at := to_local(enemy.global_position)
	if absf(at.x)>3.4 or at.z<FRONT or at.z>FRONT+2.6:
		return false
	var you := to_local(game.player.global_position)
	return enemy.get_meta("job","")=="tanker" or absf(you.x)<YardShop.WIDE*.5 and absf(you.z)<YardShop.DEEP*.5


# One tick of fists on the door.
func beat(enemy: CharacterBody3D, brain) -> void:
	brain.enter("attack")
	brain.face(to_global(Vector3(clampf(to_local(enemy.global_position).x,-1.5,1.5),0,FRONT)))
	var next := int(enemy.get_meta("beat",40))-1
	if next==20:
		brain.swing()
	if next<=0:
		next = 58
		shudder()
	enemy.set_meta("beat",next)
	hold -= 1
	if told==0:
		told = 1
		game.notify("They are at the doors of Shed 9")
	elif told==1 and hold<HOLD/2:
		told = 2
		game.notify("Shed 9   ·   The doors are giving")
	if hold<=0:
		give()


# Scorched and holed the same way every building is.
static func scar(leaf: Node3D, much: float) -> void:
	for view: MeshInstance3D in leaf.find_children("*","MeshInstance3D",true,false):
		view.set_instance_shader_parameter("harm",much)


func shudder() -> void:
	var at := to_global(Vector3(0,1.6,FRONT))
	game.sounds.at("steel",at,5,.55)
	game.shake.blast(at,.18,26)
	for i in 2:
		game.armory.vfx.burst("dirt",to_global(Vector3(randf_range(-2.2,2.2),.08,FRONT+.12)),global_basis.z)
	game.armory.vfx.burst("metal",to_global(Vector3(randf_range(-1.6,1.6),randf_range(.9,2.4),FRONT+.12)),global_basis.z)
	# They hang from the rail, so the foot goes in first, a little further every time.
	var bow := (1-hold/float(HOLD))*.075
	for leaf in leaves:
		leaf.position.z = FRONT-bow*YardShop.TALL
		scar(leaf,lerpf(WORN,.27,1-hold/float(HOLD)))
		var jolt := leaf.create_tween()
		jolt.tween_property(leaf,"rotation:x",bow+randf_range(.02,.04),.05)
		jolt.tween_property(leaf,"rotation:x",bow,.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# One leaf is thrown in flat, the other hangs by a wheel.
func give() -> void:
	broken = true
	var at := to_global(Vector3(0,1,FRONT))
	game.sounds.at("blast",at,3,.7)
	game.sounds.at("steel",at,8,.4)
	game.shake.blast(at,.6,50)
	game.yard.defense.arrival.puff(at,1.6)
	game.notify("Shed 9 is open   ·   Get them off the tanker")
	if slide:
		slide.kill()
	for leaf in leaves:
		solid(leaf,false)
	slide = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_property(leaves[0],"rotation",Vector3(-PI*.5+.03,.12,0),.55)
	slide.tween_property(leaves[0],"position",Vector3(-2.2,.2,FRONT-.4),.55)
	slide.tween_property(leaves[1],"rotation",Vector3(.05,0,.16),.4)
	slide.tween_property(leaves[1],"position:x",3.6,.4)


func solid(leaf: StaticBody3D, on: bool) -> void:
	for shape: CollisionShape3D in leaf.find_children("*","CollisionShape3D",true,false):
		shape.set_deferred("disabled",not on)


# Somebody hangs them again when the shooting stops.
func mend() -> void:
	if hold==HOLD:
		return
	hold = HOLD
	told = 0
	if not broken:
		for leaf in leaves:
			scar(leaf,WORN)
			leaf.position.z = FRONT
			leaf.rotation = Vector3.ZERO
		return
	broken = false
	opened = false
	if slide:
		slide.kill()
	for i in 2:
		leaves[i].transform = Transform3D(Basis.IDENTITY,Vector3(SHUT[i],.1,FRONT))
		solid(leaves[i],true)
		scar(leaves[i],WORN)


# Whoever is at the valve when the seal goes gets a mouthful, and it agrees with him.
static func drink(session, crowd: Array, tap: Vector3) -> int:
	var many := 0
	for enemy in crowd:
		if not is_instance_valid(enemy) or not session.targets.has(enemy) or enemy.get_meta("job","")!="tanker" or enemy.position.distance_to(tap)>4.5:
			continue
		many += 1
		enemy.set_meta("hp",int(enemy.get_meta("hp"))+int(session.enemies[enemy.get_meta("enemy")].max_hp)*2)
		enemy.set_meta("drunk",true)
		# Bigger all through: it hits harder, and there is more of it to hit.
		var brain: Node = enemy.get_node("Brain")
		brain.spec = brain.spec.duplicate()
		brain.spec.game_damage = ceili(float(brain.spec.game_damage)*FURY)
		var frame: CollisionShape3D = enemy.get_child(0)
		frame.shape.height *= GROWN
		frame.shape.radius *= 1.15
		frame.position.y *= GROWN
		var visual: Node3D = enemy.get_node("VisualRoot")
		enemy.create_tween().tween_property(visual,"scale",visual.scale*GROWN,2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if session.score:
			session.score.cry(enemy,"roar")
	return many
