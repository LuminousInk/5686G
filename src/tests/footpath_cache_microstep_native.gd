extends SceneTree
# Detached native collision fixture for route cache classifications. This
# fixture deliberately positions a synthetic player, never a real campaign.
const Footpath = preload("res://first_watch/play/footpath.gd")

class MockGame extends Node3D:
	var player := CharacterBody3D.new()
	var convoy := ConvoyState.new()
	var yard := {"placed":[]}
	func ray(a: Vector3,b: Vector3,exclude: Array[RID]) -> Dictionary:
		var query := PhysicsRayQueryParameters3D.create(a,b,1,exclude)
		return get_world_3d().direct_space_state.intersect_ray(query)

class MockCamp extends RefCounted:
	var target := Vector3.ZERO
	var packed := false
	func usable(id: String) -> bool:
		return id=="crate"
	func aim_at(_id: String) -> Vector3:
		return target

var game := MockGame.new()
var camp := MockCamp.new()
var trail
var solids: Array[StaticBody3D] = []
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,label: String) -> void:
	print("FOOTPATH_CACHE ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed+=1
	else:
		failed+=1

func box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	var hit := CollisionShape3D.new()
	var geometry := BoxShape3D.new()
	geometry.size=size
	hit.shape=geometry
	body.add_child(hit)
	game.add_child(body)
	body.position=at
	solids.append(body)

func settle() -> void:
	await physics_frame
	await physics_frame

func put_player(at: Vector2) -> void:
	game.player.position=Vector3(at.x,0.,at.y)
	await settle()

func setup_route(aisles: Array, at: Vector2, target: Vector3) -> void:
	trail=Footpath.new()
	camp.target=target
	trail.setup({"game":game,"camp":camp,"book":{"aisles":aisles}})
	await put_player(at)

func clear_solids() -> void:
	for body in solids:
		body.queue_free()
	solids.clear()
	await settle()

func direct_microstep() -> void:
	box(Vector3(-1.,.89,0.),Vector3(.6,1.78,.6))
	await settle()
	var from := Vector2(-2.,.70)
	var moved := Vector2(-2.,.47)
	var target := Vector3(2.,.69,.70)
	var goal := Vector2(target.x,target.z)
	await setup_route([],from,target)
	var initial: PackedVector2Array = trail.route("crate")
	expect(initial.size()==2 and trail.route_kind==Footpath.RouteKind.DIRECT and trail._approach(from,goal,"crate"),"native clear direct approach admitted")
	var same: PackedVector2Array = trail.route("crate")
	expect(same==initial and trail.route_kind==Footpath.RouteKind.DIRECT,"stationary direct cache retained")
	expect(from.distance_squared_to(moved)<.179 and trail._clear(from,moved),"microstep physically clear and inside unchanged cache radius")
	await put_player(moved)
	expect(not trail._approach(moved,goal,"crate"),"actual native new direct leg blocked after tiny movement")
	var after: PackedVector2Array = trail.route("crate")
	expect(after.is_empty() and trail.route_kind==Footpath.RouteKind.BLOCKED,"cached direct cannot become false walkable leg")
	var blocked: PackedVector2Array = trail.route("crate")
	expect(blocked.is_empty() and trail.route_kind==Footpath.RouteKind.BLOCKED,"stationary blocked cache remains honest")
	await clear_solids()

func detour_microstep() -> void:
	box(Vector3(0.,.89,0.),Vector3(.8,1.78,.8))
	box(Vector3(-1.45,.89,-.10),Vector3(.15,1.78,.15))
	await settle()
	var from := Vector2(-2.,0.)
	var moved := Vector2(-2.,-.25)
	var target := Vector3(2.,.69,0.)
	var goal := Vector2(target.x,target.z)
	await setup_route([[-.8,1.2],[1.,1.2]],from,target)
	var initial: PackedVector2Array = trail.route("crate")
	var valid: bool = initial.size()>=3 and trail.route_kind==Footpath.RouteKind.DETOUR
	expect(valid and not trail._approach(from,goal,"crate"),"actual native sparse detour admitted around obstruction")
	if not valid:
		await clear_solids()
		return
	var first: Vector2 = initial[1]
	expect(trail._clear(from,first),"original detour first leg actually clear")
	expect(from.distance_squared_to(moved)<.179 and trail._clear(from,moved),"detour microstep physically clear inside cache radius")
	await put_player(moved)
	expect(not trail._clear(moved,first),"actual old detour first leg obstructed after microstep")
	expect(not trail._approach(moved,goal,"crate"),"direct remains obstructed")
	var after: PackedVector2Array = trail.route("crate")
	var honest: bool = after.is_empty() and trail.route_kind==Footpath.RouteKind.BLOCKED
	if after.size()>=3 and trail.route_kind==Footpath.RouteKind.DETOUR:
		honest = trail._clear(moved,after[1])
	expect(honest,"cached detour first leg is rejected or recomputed to actual clear leg")
	await clear_solids()

func far_microstep() -> void:
	var from := Vector2(1.9,-3.)
	var moved := Vector2(2.1,-3.)
	var target := Vector3(35.,.69,-3.)
	var goal := Vector2(target.x,target.z)
	await setup_route([],from,target)
	var far: PackedVector2Array = trail.route("crate")
	expect(far.is_empty() and trail.route_kind==Footpath.RouteKind.FAR,"far remains directional, no walkable distance")
	expect(from.distance_squared_to(moved)<.179 and trail._clear(from,moved),"far crossing microstep physically clear within cache radius")
	await put_player(moved)
	var near: PackedVector2Array = trail.route("crate")
	expect(near.size()==2 and trail.route_kind==Footpath.RouteKind.DIRECT and trail._approach(moved,goal,"crate"),"crossing existing 33m threshold rechecks and admits actual clear near route")

func run() -> void:
	root.add_child(game)
	game.add_child(game.player)
	game.player.collision_layer=0
	game.player.collision_mask=1
	await settle()
	await direct_microstep()
	await detour_microstep()
	await far_microstep()
	print("FOOTPATH_CACHE RESULT passed=",passed," failed=",failed)
	quit(0 if failed==0 else 1)
