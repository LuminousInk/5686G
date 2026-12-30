class_name Slugs
extends Node3D

# Slow rounds that can be seen and sidestepped: heavy slugs, barbs. One small pool for the whole game.
const POOL := 32
const LIFE := 150
var game
var rows := []
var next := 0
static var rod: CapsuleMesh


static func of(session) -> Slugs:
	var found: Slugs = session.get_node_or_null("Slugs")
	if not found:
		found = Slugs.new()
		found.name = "Slugs"
		found.game = session
		session.add_child(found)
	return found


func _init() -> void:
	for i in POOL:
		var node := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = .055
		mesh.height = .5
		mesh.radial_segments = 8
		mesh.rings = 2
		mesh.material = Viewmodel.light_paint(Color("ff8a34"),4)
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		var halo := ShotFx.sprite(.5,Color("ff6a1c"),1.6)
		node.add_child(halo)
		add_child(node)
		rows.append({"node":node,"halo":halo,"left":0,"way":Vector3.ZERO,"harm":0,"owner":null,"skip":[]})


func fire(owner, from: Vector3, at: Vector3, speed: float, harm: int, tint := Color("ff8a34"), wide := 1.0) -> void:
	var row: Dictionary = rows[next]
	next = (next+1)%POOL
	var way := from.direction_to(at)
	row.left = LIFE
	row.way = way*speed/60.0
	row.harm = harm
	row.owner = owner
	row.skip = (owner.squad.rids if owner.squad else [owner.actor.get_rid()]).duplicate()
	row.node.global_position = from
	row.node.basis = Basis(Quaternion(Vector3.UP,way)).scaled_local(Vector3(wide,1,wide)) if absf(way.y)<.999 else Basis()
	row.node.mesh.material.albedo_color = tint
	row.halo.mesh.material.albedo_color = tint
	row.halo.scale = Vector3.ONE*wide
	row.node.show()


func clear() -> void:
	for row in rows:
		row.left = 0
		row.node.hide()


func live() -> int:
	return rows.filter(func(row): return row.left>0).size()


func _physics_process(_delta: float) -> void:
	for row in rows:
		if row.left<=0:
			continue
		row.left -= 1
		var from: Vector3 = row.node.global_position
		var to: Vector3 = from+row.way
		var hit: Dictionary = game.ray(from,to,row.skip)
		if hit.is_empty() and row.left>0:
			row.node.global_position = to
			continue
		row.left = 0
		row.node.hide()
		if hit:
			land(row,hit)


func land(row: Dictionary, hit: Dictionary) -> void:
	var body: Object = hit.collider
	var owner = row.owner if is_instance_valid(row.owner) else null
	if body==game.player or body==game.car and game.car.driving:
		game.damage(row.harm,hit.position-row.way.normalized()*8)
		game.shake.add(.18)
	elif body.has_meta("piece") and body.has_meta("at"):
		game.yard.damage(body.get_meta("at"),row.harm)
	elif owner and body.has_meta("hp") and body in owner.eyes.friends():
		owner.harm(body,row.harm)
	if body!=game.player:
		game.armory.vfx.burst("metal",hit.position,hit.normal)
	game.sounds.at("metal",hit.position,-4)
