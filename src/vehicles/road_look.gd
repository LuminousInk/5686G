class_name RoadLook
extends Node3D

# What is seen and heard of an enemy car: model or plain boxes, turning wheels, crew, smoke, wreckage.
const GUN := Vector3(0,1.45,.7)
static var skins := {}
var car: RoadCar
var model: Node3D
var hull := Node3D.new()
var wheels := []
var crew: Node3D
var flash: Node3D
var smoke: CPUParticles3D
var trail: CPUParticles3D
var flame: MeshInstance3D
var sparks: CPUParticles3D
var hum := AudioStreamPlayer3D.new()
var bang := AudioStreamPlayer3D.new()
var roll := 0.0
var lean := Vector2.ZERO
var last := Vector3.ZERO
var bits := []
var dark := 0.0


func setup(owner_car: RoadCar) -> void:
	car = owner_car
	name = "VisualRoot"
	add_child(hull)
	model = Visuals.mount(hull,car.spec)
	if model:
		model.scale = Vector3.ONE*car.spec.scale
		paint(false)
		for part: MeshInstance3D in model.find_children("*Wheel*","MeshInstance3D",true,false):
			wheel(part)
	else:
		boxes()
	if car.spec.has("crew"):
		var seat: Array = car.spec.crew
		crew = Visuals.pivot(hull,"Crew",Vector3(seat[0],seat[1],seat[2]))
		if Visuals.mount(crew,{"mesh_path":"res://archive/characters/raider.gltf"}):
			preload("res://actors/humanoid.gd").animate(crew,"attack")
	flash = preload("res://actors/humanoid.gd").barrel_flash()
	(crew if crew else hull).add_child(flash)
	if not crew:
		flash.position = GUN
	var few: bool = Picture.simple()
	smoke = VfxParts.puff(hull,6 if few else 14,1.3,.4,2.0)
	smoke.position = Vector3(0,1.0,car.half.y*.5)
	trail = VfxParts.puff(hull,6 if few else 14,1.4,.5,2.4)
	trail.position = Vector3(0,.25,-car.half.y*.8)
	trail.color = Color(.72,.58,.42,.32)
	flame = ShotFx.sprite(1.5,Color("ff7a24"),2.6,true)
	flame.position = Vector3(0,1.1,car.half.y*.4)
	flame.hide()
	hull.add_child(flame)
	sparks = VfxParts.grit(self,12,Vector3(.02,.16,.02),true)
	sparks.top_level = true
	for voice: AudioStreamPlayer3D in [hum,bang]:
		voice.unit_size = 8
		voice.max_distance = 110
		add_child(voice)


# Three cars share one painted atlas, so one worn copy and one burnt copy serve them all.
func paint(burnt: bool) -> void:
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var source: Material = part.mesh.surface_get_material(i)
			var id := "%s%s%s" % [car.kind,source.resource_name if source else "",burnt]
			if not skins.has(id):
				var skin := StandardMaterial3D.new()
				skin.roughness = .82
				if source and source.resource_name=="Atlas":
					skin.albedo_texture = source.albedo_texture
					skin.albedo_color = Color(.66,.57,.48)
					skin.metallic = .25
					skin.normal_enabled = true
					skin.normal_texture = preload("res://rendering/materials/iron_normal.png")
					skin.normal_scale = .7
					skin.uv1_triplanar = false
				elif source and source.resource_name=="Headlights":
					skin.albedo_color = Color("ffe2b0")
					skin.emission_enabled = true
					skin.emission = Color("ffd89a")
					skin.emission_energy_multiplier = 2.2
				else:
					skin.albedo_color = Color("8a1a0e")
					skin.emission_enabled = true
					skin.emission = Color("ff2a12")
				if burnt:
					skin.albedo_color = Color(.09,.08,.075)
					skin.emission_enabled = false
					skin.roughness = 1
				skins[id] = skin
			part.set_surface_override_material(i,skins[id])


# Imported wheels keep their origin at the car's middle. Hang each on its own hub.
func wheel(part: MeshInstance3D) -> void:
	var box: AABB = part.transform*part.mesh.get_aabb()
	var hub := Node3D.new()
	hub.position = box.get_center()
	part.get_parent().add_child(hub)
	var kept := part.transform
	part.get_parent().remove_child(part)
	part.owner = null
	hub.add_child(part)
	part.transform = Transform3D(kept.basis,kept.origin-hub.position)
	wheels.append({"node":hub,"front":hub.position.z>0,"radius":box.size.y*.5})


func boxes() -> void:
	var yard = car.game.yard
	yard.block(hull,Vector3(car.half.x*1.7,.6,car.half.y*1.95),Vector3(0,.75,0),Color("6a3b28"))
	yard.block(hull,Vector3(car.half.x*1.5,car.spec.height-1.0,car.half.y*.9),Vector3(0,.5+car.spec.height*.5,-.2),Color("3c3a38"))
	for z: float in [car.half.y*.62,-car.half.y*.62]:
		for x: float in [car.half.x*.85,-car.half.x*.85]:
			var hub := Visuals.pivot(hull,"Hub",Vector3(x,.42,z))
			yard.block(hub,Vector3(.3,.8,.8),Vector3.ZERO,Color("242325"))
			wheels.append({"node":hub,"front":z>0,"radius":.42})


func muzzle() -> Vector3:
	return flash.global_position


func shoot(to: Vector3, hit: bool) -> void:
	flash.show()
	flash.rotation.z = randf()*PI
	dark = .05
	var from := muzzle()
	car.game.armory.vfx.shoot(from,to,(from-to).normalized(),"metal" if hit else "dirt",false,Color("ff8a4a"),150)
	car.game.audio.spatial("combat.enemy_shot",from,1.2)


# Turn the crew toward what they shoot at.
func aim(point: Vector3) -> void:
	if crew:
		var at := hull.to_local(point)-crew.position
		crew.rotation.y = lerp_angle(crew.rotation.y,atan2(at.x,at.z),.2)


func clang(at: Vector3, hard: float) -> void:
	sparks.global_position = at
	sparks.direction = Vector3.UP
	sparks.restart()
	sound(bang,"crash",clampf(hard*.08,.15,1.3),randf_range(.8,1.2))


func dust(hard: float) -> void:
	trail.restart()
	sound(bang,"thump",clampf(hard*.08,.1,.8),1)


func sound(voice: AudioStreamPlayer3D, id: String, volume: float, pitch: float) -> void:
	if TruckSound.tones.has(id):
		voice.stream = TruckSound.tones[id]
		voice.volume_db = linear_to_db(volume)
		voice.pitch_scale = pitch
		voice.play()


func tick(delta: float) -> void:
	dark -= delta
	if dark<=0:
		flash.hide()
	var speed := car.pace()
	var worn := car.health()
	smoke.emitting = worn<.6 or car.dead
	smoke.color = Color(.42,.4,.38,.3).lerp(Color(.06,.055,.05,.8),clampf(1-worn/.6,0,1))
	flame.visible = car.dead or worn<.25
	flame.scale = Vector3.ONE*randf_range(.6,1.25)
	trail.emitting = car.grounded and absf(speed)>7 and not car.dead
	for bit in bits:
		fly(bit,delta)
	if car.dead:
		hum.stop()
		return
	# The body leans out of turns and squats under power.
	var push := (car.vel-last)/maxf(delta,.001)
	last = car.vel
	var want := Vector2(clampf(push.dot(car.basis.x)*.006,-.13,.13),clampf(-push.dot(car.basis.z)*.004,-.07,.07))
	lean = lean.lerp(want,1-exp(-delta*7))
	hull.rotation = Vector3(lean.y,0,lean.x)
	roll = wrapf(roll+speed/.42*delta,-PI,PI)
	for row in wheels:
		row.node.basis = Basis(Vector3.UP,car.steer*.45 if row.front else 0.0)*Basis(Vector3.RIGHT,roll)
	if TruckSound.tones.has("high") and not hum.playing:
		hum.stream = TruckSound.tones.high
		hum.volume_db = -7
		hum.play(randf()*.4)
	hum.pitch_scale = clampf(.55+absf(speed)*.028+car.throttle*.12,.4,2)


# Wheels leave on their own business. The rest goes black.
func burst() -> void:
	hum.stop()
	flash.hide()
	if crew:
		crew.hide()
	hull.rotation = Vector3.ZERO
	if model:
		paint(true)
	for row in wheels:
		var at: Transform3D = row.node.global_transform
		row.node.get_parent().remove_child(row.node)
		add_child(row.node)
		row.node.top_level = true
		row.node.global_transform = at
		var out := (at.origin-car.position)*Vector3(1,0,1)
		bits.append({"node":row.node,"vel":car.vel*.7+out.normalized()*randf_range(3,7)+Vector3.UP*randf_range(5,11),"spin":randf_range(6,16),"floor":car.floor_y+row.radius})
	sound(bang,"crash",1.3,.7)


func fly(bit: Dictionary, delta: float) -> void:
	var node: Node3D = bit.node
	bit.vel.y -= 16*delta
	node.global_position += bit.vel*delta
	node.rotate_object_local(Vector3.RIGHT,bit.spin*delta)
	if bit.vel.y<0:
		bit.floor = car.fight.ground(node.global_position)+.36
		if node.global_position.y<bit.floor:
			node.global_position.y = bit.floor
			bit.vel = Vector3(bit.vel.x*.75,-bit.vel.y*.5 if bit.vel.y<-1.5 else 0.0,bit.vel.z*.75)
			bit.spin *= .8
