class_name LooseProps
extends Node3D

# Cans, bottles, buckets and tyres that a boot or a round can send rolling. They live on their own layer: nothing walks
# into them, no path is cut round them and no shot is stopped by them, so they can never change a fight.
# They sleep when nobody touches them. Without the models there are none.
const LAYER := 1<<14
const KINDS := {
	"can":{"model":"loose/can_rusted","size":Vector2(.062,.15),"mass":.12,"sound":"prop.can"},
	"tin":{"model":"loose/oil_tin","size":Vector2(.062,.2),"mass":.3,"sound":"prop.can"},
	"flask":{"model":"loose/bleach_bottle","size":Vector2(.044,.29),"mass":.15,"sound":"prop.tyre"},
	"bottle":{"model":"loose/wine_bottles_01","only":"bordeaux","size":Vector2(.037,.298),"mass":.6,"sound":"impact.glass","breaks":true},
	"bucket":{"model":"sets/wooden_bucket","size":Vector2(.15,.27),"mass":2.2,"sound":"prop.plank"},
	"tyre":{"model":"yard/tyre","size":Vector2(.33,.2),"mass":9.0,"sound":"prop.tyre"}}
const PLACES := [["can",4.6,16.1],["can",6.9,16.8],["tin",6.8,17.5],["bottle",4.5,17.1],["bottle",4.3,16.8],["bucket",7.4,18.2],["tyre",13.6,14.6],
	["can",-13.2,11.5],["can",-12.7,12.0],["bottle",-12.9,11.4],["tin",-13.6,11.9],["flask",3.4,17.6],["can",3.9,17.2],["tyre",-14.4,13.6],["bucket",-13.4,13.0]]
var game
var items: Array[Dictionary] = []
var beat := 0


func _init(session) -> void:
	name = "LooseProps"
	game = session


func _ready() -> void:
	await get_tree().physics_frame
	for row in PLACES:
		var path := "res://archive/%s.gltf" % KINDS[row[0]].model
		if ResourceLoader.exists(path,"PackedScene"):
			drop(row[0],Vector3(row[1],0,row[2]))
	game.armory.vfx.passed.connect(pierce)


func drop(kind: String, at: Vector3) -> void:
	var spec: Dictionary = KINDS[kind]
	var body := RigidBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 1|LAYER
	body.mass = spec.mass
	body.angular_damp = .6
	body.linear_damp = .15
	body.contact_monitor = true
	body.max_contacts_reported = 1
	var shape := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = spec.size.x
	drum.height = spec.size.y
	shape.shape = drum
	body.add_child(shape)
	var model := Visuals.mount(body,{"mesh_path":"res://archive/%s.gltf" % spec.model})
	fit(model,spec)
	var under: Dictionary = game.ray(at+Vector3.UP*1.2,at+Vector3.DOWN*2,[game.player.get_rid()])
	var home := Transform3D(Basis(Vector3.UP,at.x*7.0+at.z),under.get("position",at)+Vector3.UP*(spec.size.y*.5+.01))
	body.transform = home
	add_child(body)
	var item := {"body":body,"kind":kind,"spec":spec,"home":home,"quiet":0.0}
	items.append(item)
	body.body_entered.connect(func(_other): knock(item))


# Centres the art on its body, lays a tyre down and keeps one bottle of the four.
func fit(model: Node3D, spec: Dictionary) -> void:
	var box := AABB()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if spec.has("only") and not String(part.name).contains(spec.only):
			part.free()
			continue
		part.visibility_range_end = 45
		var way := Transform3D.IDENTITY
		var step: Node = part
		while step!=model.get_parent():
			way = step.transform*way
			step = step.get_parent()
		var mine := way*part.get_aabb()
		box = mine if box.size==Vector3.ZERO else box.merge(mine)
	if box.size.y>maxf(box.size.x,box.size.z)*1.5 and spec.size.x>spec.size.y:
		var thin := Vector3.RIGHT if box.size.x>box.size.z else Vector3.BACK
		model.transform = Transform3D(Basis(thin,PI/2),Vector3.ZERO)*model.transform
		box = Transform3D(Basis(thin,PI/2),Vector3.ZERO)*box
	model.position -= box.get_center()


func knock(item: Dictionary) -> void:
	var speed: float = item.body.linear_velocity.length()+item.body.angular_velocity.length()*item.spec.size.x
	if item.quiet>0 or speed<.35:
		return
	item.quiet = .14
	game.score.bank.at(item.spec.sound,item.body.global_position,lerpf(-20,-2,clampf(speed/5,0,1)),randf_range(.94,1.06))


# A round goes on through. What it clips jumps along its path.
func pierce(from: Vector3, to: Vector3) -> void:
	for item in items:
		var body: RigidBody3D = item.body
		if not body.visible:
			continue
		var near := Geometry3D.get_closest_point_to_segment(body.global_position,from,to)
		var off := body.global_position-near
		if off.length()>maxf(item.spec.size.x,item.spec.size.y*.5) or Vector2(off.x,off.z).length()>item.spec.size.x*1.15:
			continue
		if item.spec.has("breaks"):
			shatter(item,from.direction_to(to))
			continue
		var push := from.direction_to(to)*randf_range(2.2,3.6)+Vector3.UP*randf_range(1.2,2.4)
		body.apply_impulse(push*minf(body.mass,.9),near-body.global_position)
		game.armory.vfx.burst("tin" if item.kind in ["can","tin"] else "wood",near,-from.direction_to(to))
		game.score.bank.at(item.spec.sound,near,3)


func shatter(item: Dictionary, way: Vector3) -> void:
	var body: RigidBody3D = item.body
	game.armory.vfx.burst("glass",body.global_position,(Vector3.UP-way*.4).normalized())
	game.score.bank.at("impact.glass",body.global_position,2)
	body.hide()
	body.freeze = true
	body.collision_layer = 0
	body.collision_mask = 0


func _physics_process(delta: float) -> void:
	beat += 1
	var player: CharacterBody3D = game.player
	var at := player.global_position
	var go := Vector3(player.velocity.x,0,player.velocity.z)
	var pace := go.length()
	for i in items.size():
		var item: Dictionary = items[i]
		item.quiet = maxf(0,item.quiet-delta)
		if pace<.8 or not item.body.visible:
			continue
		var off: Vector3 = item.body.global_position-at
		if off.y>.6 or off.y<-.4 or Vector2(off.x,off.z).length_squared()>pow(.36+item.spec.size.x,2) or off.dot(go)<=0 or item.quiet>0:
			continue
		var body: RigidBody3D = item.body
		body.apply_impulse((go*randf_range(.5,.85)+Vector3.UP*randf_range(.4,1.1)+off*.8)*minf(body.mass,2.4),Vector3.UP*-.02)
		item.quiet = .22
		game.score.bank.at(item.spec.sound,body.global_position,lerpf(-12,0,pace/7))
	if beat%120==0:
		for item in items:
			if item.body.global_position.y<-8:
				item.body.linear_velocity = Vector3.ZERO
				item.body.transform = item.home
