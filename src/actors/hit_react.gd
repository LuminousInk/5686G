class_name HitReact
extends RefCounted

# What a wounded enemy shows: a short additive flash and a jolt through the upper body. Damage and AI are untouched.
const LIFE := .13
static var paints := {}


static func play(actor: CharacterBody3D, game, remaining: int, staggers: bool, strength := .6) -> void:
	var look: Node3D = actor.get_node_or_null("VisualRoot")
	if not look:
		return
	flash(actor,look,remaining<=0)
	if remaining<=0 or Feel.live.flinch<=0 or (staggers and not actor.has_meta("rag") and strength<=0):
		return
	# The model faces the other way inside its root, so a shove from the front leans it back.
	var away: Vector3 = (game.player.global_position.direction_to(actor.global_position)*Vector3(1,0,1)).normalized()
	if actor.has_meta("rag"):
		if not staggers:
			actor.get_meta("rag").stagger(&"UpperChest",away*3.2*Feel.live.flinch)
		return
	if strength<=0 or Flinch.hit(actor,clampf(strength*Feel.live.flinch,0,1)):
		return
	# Something without a pain of its own rocks on its feet.
	var local := away*look.global_basis.orthonormalized()
	var lean := Vector3(local.z,0,-local.x)*.17*Feel.live.flinch
	var home: Vector3 = look.get_meta("stance",look.rotation)
	look.set_meta("stance",home)
	restart(actor,"jolt",func(tween: Tween):
		tween.tween_property(look,"rotation",home+lean,.05).set_ease(Tween.EASE_OUT)
		tween.tween_property(look,"rotation",home,.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


static func flash(actor: CharacterBody3D, look: Node3D, down: bool) -> void:
	var paint: StandardMaterial3D = paints.get(actor.get_instance_id())
	if not paint:
		paint = StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paints[actor.get_instance_id()] = paint
		actor.tree_exiting.connect(func():
			# Somebody can be cleared away mid-flash; take the paint off before it goes.
			# Hats and plates may have been knocked off him by then.
			for mesh in paint.get_meta("on",[]):
				if is_instance_valid(mesh) and mesh.material_overlay==paint:
					mesh.material_overlay = null
			paints.erase(actor.get_instance_id()))
	var meshes := look.find_children("*","MeshInstance3D",true,false)
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = paint
	paint.set_meta("on",paint.get_meta("on",[])+meshes.filter(func(mesh): return mesh not in paint.get_meta("on",[])))
	paint.albedo_color = Color(1,.42,.2,.2) if down else Color(1,.75,.5,.13)
	restart(actor,"flash",func(tween: Tween):
		tween.tween_property(paint,"albedo_color:a",0.0,LIFE)
		tween.tween_callback(func():
			for mesh in meshes:
				if is_instance_valid(mesh):
					mesh.material_overlay = null))


# One tween per effect. A new hit replaces the last.
static func restart(actor: Node, id: String, build: Callable) -> void:
	var old: Tween = actor.get_meta(id) if actor.has_meta(id) else null
	if old and old.is_valid():
		old.kill()
	var tween := actor.create_tween()
	actor.set_meta(id,tween)
	build.call(tween)
