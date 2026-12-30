extends RefCounted

# A local weather and attention sample on a civilian already in view.
var heard := Vector3.ZERO
var age := 4.
var strength := 0.
var attention := 0.
var wind := 0.
var brace := 0.
var water := 0.
var band := 0
var cloth: StandardMaterial3D
var color := Color.WHITE
var rough := 1.


func hear(at: Vector3, weight: float, delay: float) -> void:
	heard = at
	strength = weight
	age = -delay


func drying() -> bool:
	return water>.008 or wind>.008 or band!=0


func drench(visual: Node3D, weather: float, moisture: float) -> void:
	wind = weather
	# Wet cloth retains water after walking under a roof. Quantize material
	# updates to keep constant dampness from invalidating draw instances.
	water = lerpf(water,moisture,.31 if moisture>water else .045)
	var next := roundi(water*18.)
	if next==band:
		return
	band = next
	if not cloth:
		var body: MeshInstance3D = visual.get_meta("anatomy").get_node("Clothes")
		var paint := body.get_active_material(0)
		if not paint is StandardMaterial3D:
			return
		cloth = paint.duplicate()
		color = cloth.albedo_color
		rough = cloth.roughness
		visual.set_meta("rainwear",cloth)
		body.set_surface_override_material(0,cloth)
	# Surface zero is the jacket. Skin and eye highlights stay independent.
	var wet := band/18.
	cloth.albedo_color = color.lerp(Color(.66,.69,.72),wet)
	cloth.roughness = rough*(1.-.32*wet)


func pose(skin: Skeleton3D, joints: Dictionary, dt: float, focused: bool) -> void:
	age += dt
	var jerk := smoothstep(0.,.086,age)*(1.-smoothstep(.115,.63,age))*strength
	var notice := smoothstep(.071,.38,age)*(1.-smoothstep(.95,1.88,age))
	attention = 0. if focused else notice*minf(1.,strength*1.5)
	brace = lerpf(brace,wind,1.-exp(-dt*3.4))
	if brace<.002 and jerk<.002 and attention<.002:
		return
	var load := (brace*(.934+.066*sin(age*3.1))+jerk)*(.37 if focused else 1.)
	_turn(skin,joints.Spine,Vector3(load*.054,0,0))
	_turn(skin,joints.UpperChest,Vector3(load*.059,0,0))
	_turn(skin,joints.Neck,Vector3(-load*.053+jerk*.089,0,0))
	_turn(skin,joints.Head,Vector3(jerk*.134+load*.042,0,0))
	for shoulder in [&"LeftShoulder",&"RightShoulder"]:
		var i: int = joints[shoulder]
		var socket := skin.get_bone_pose_position(i)
		skin.set_bone_pose_position(i,socket+Vector3.UP*load*.021)
	if attention>.002:
		var goal := skin.to_local(heard)-skin.get_bone_global_pose(joints.Head).origin
		var turn := clampf(atan2(goal.x,goal.z),-.81,.81)*attention
		var pitch := -clampf(atan2(goal.y,Vector2(goal.x,goal.z).length()),-.28,.39)*attention
		_turn(skin,joints.Neck,Vector3(pitch*.31,turn*.37,0))
		_turn(skin,joints.Head,Vector3(pitch*.69,turn*.63,0))


func _turn(rig: Skeleton3D, i: int, tilt: Vector3) -> void:
	rig.set_bone_pose_rotation(i,Quaternion.from_euler(tilt)*rig.get_bone_pose_rotation(i))
