class_name DriveTrail
extends Node3D

# Dust on loose ground, rubber on pavement. All tyre marks share one draw call.
const MARKS := 128
const LOOSE := {"dirt":1.0,"yard":.55,"pavement":0.0,"metal":0.0}
var car
var clouds := []
var strip := VfxParts.holes(MARKS)
var cursor := 0
var last := {}


func setup(vehicle) -> void:
	car = vehicle
	name = "DriveTrail"
	top_level = true
	car.add_child(self)
	for i in 2:
		var cloud := VfxParts.puff(self,22,1.7,.5,2.6)
		cloud.color = Color(.71,.56,.4,.4)
		cloud.spread = 50
		clouds.append(cloud)
	var plate := PlaneMesh.new()
	plate.size = Vector2.ONE
	var rubber := StandardMaterial3D.new()
	rubber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rubber.vertex_color_use_as_albedo = true
	rubber.roughness = .8
	plate.material = rubber
	strip.multimesh.mesh = plate
	add_child(strip)


func tick() -> void:
	var index := 0
	for wheel: VehicleWheel3D in car.feel.wheels:
		if wheel.use_as_steering:
			continue
		var touching: bool = wheel.is_in_contact()
		var foot: Vector3 = wheel.global_position-car.global_basis.y*(wheel.wheel_radius-.02)
		var cloud: CPUParticles3D = clouds[index]
		index += 1
		var loose: float = LOOSE[car.feel.surface]
		var thick: float = loose*(clampf(absf(car.feel.pace())/17,0,1)+car.feel.slip*.8)
		cloud.emitting = touching and thick>.1
		if cloud.emitting:
			cloud.global_position = foot+Vector3.UP*.12
			cloud.color.a = clampf(thick*.42,.05,.5)
			cloud.initial_velocity_min = .5+thick
			cloud.initial_velocity_max = 1.3+thick*2.2
		if touching and loose==0 and car.feel.slip>.22:
			rub(wheel,foot)
		else:
			last.erase(wheel)


func rub(wheel: VehicleWheel3D, foot: Vector3) -> void:
	if not last.has(wheel):
		last[wheel] = foot
		return
	var run: Vector3 = foot-last[wheel]
	if run.length()<.35:
		return
	if run.length()<3:
		var up: Vector3 = car.global_basis.y
		var along := run.normalized()
		var across := up.cross(along).normalized()
		strip.multimesh.set_instance_transform(cursor,Transform3D(Basis(across*.24,up,along*(run.length()+.05)),(foot+last[wheel])*.5+up*.015))
		strip.multimesh.set_instance_color(cursor,Color(.05,.045,.04,clampf(car.feel.slip,.25,.65)))
		cursor = (cursor+1)%MARKS
		strip.multimesh.visible_instance_count = maxi(strip.multimesh.visible_instance_count,cursor if cursor else MARKS)
	last[wheel] = foot
