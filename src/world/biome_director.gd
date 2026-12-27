extends Node

const CLIMATES := {
	"iron":["dcc9b4",.00066],"metro":["52c06e",.0032],"chalk":["d7c4ad",.00081],
	"scorch":["b67452",.00122],"hollow":["bc9585",.00095],"blacktop":["dcc7a7",.00098]}
var current := "iron"
var exposure := 0.0
var ambient := AudioStreamPlayer.new()
var motes := CPUParticles3D.new()
var world
var local_fog := FogVolume.new()
var clock := 0.0


func region(p: Vector3) -> String:
	if p.x>=-3400 and p.x<=-1500 and p.z>=-6100 and p.z<=-3000:
		return "chalk"
	if p.z<=-5200+1850*pingpong(clock/150.0,1.0):
		return "metro"
	if p.x>=800 and p.x<=1500 and p.z>=4600 and p.z<=7200:
		return "scorch"
	if p.x>=-1100 and p.x<=100 and p.z>=4900 and p.z<=6300:
		return "hollow"
	if p.z<=-2950 and p.z>=-5200:
		return "chalk"
	if p.z>=1800 or p.z<=-2400:
		return "blacktop"
	return "iron"


func setup(corridor) -> void:
	world = corridor
	add_child(ambient)
	add_child(local_fog)
	local_fog.size = Vector3(220,29,220)
	local_fog.material = FogMaterial.new()
	local_fog.material.edge_fade = .7
	local_fog.hide()
	add_child(motes)
	motes.emitting = false
	motes.amount = 180
	motes.lifetime = 5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(12,5,12)
	motes.gravity = Vector3(.55,-.55,.1)
	var quad := QuadMesh.new()
	quad.size = Vector2(.045,.045)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = paint
	motes.mesh = quad


func update(at: Vector3, dt: float, observer := false) -> void:
	clock += dt
	var next := region(at)
	if next!=current or not ambient.has_meta("biome"):
		current = next
		ambient.set_meta("biome",current)
		ambient.stop()
		var path := "res://archive/ambient/"+current+".ogg"
		if not ResourceLoader.exists(path):
			path = "res://assets/archive/LS-5C6D6D2996.wav"
		if ResourceLoader.exists(path):
			ambient.stream = load(path)
			ambient.volume_db = -45
			ambient.play()
	var phase := fmod(clock,420.)
	var sand := smoothstep(380.,392.,phase)*(1.-smoothstep(408.,420.,phase))
	if world.daylight and current not in ["iron","blacktop","chalk"]:
		sand = 0.
	var lighting = world.game.get_parent().lighting
	lighting.weather(world.daylight.environment if world.daylight else lighting.env,sand)
	if not world.daylight:
		local_fog.hide()
		motes.emitting = false
		return
	ambient.volume_db = move_toward(ambient.volume_db,-16,dt*12)
	var env: Environment = world.daylight.environment
	var haze := Color(CLIMATES[current][0])
	var sky := env.sky.sky_material as ShaderMaterial
	if sky:
		sky.set_shader_parameter("sandstorm",sand)
		var previous := float(sky.get_shader_parameter("fallout"))
		sky.set_shader_parameter("fallout",lerpf(previous,float(current=="metro"),1.-exp(-dt*1.6)))
	local_fog.visible = current in ["metro","scorch","hollow"]
	local_fog.global_position = at+Vector3.UP*5.
	local_fog.material.albedo = haze
	local_fog.material.density = .0058 if current=="metro" else .0018
	var density: float = CLIMATES[current][1]
	density = lerpf(density,.009,sand)
	haze = haze.lerp(Color("e9bb59"),sand)
	var weight := 1.-exp(-dt*1.6)
	env.fog_light_color = env.fog_light_color.lerp(haze,weight)
	env.volumetric_fog_albedo = env.volumetric_fog_albedo.lerp(haze,weight)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density,clampf(.00012+density*.59,.00043,.007),weight)
	env.fog_density = lerpf(env.fog_density,density,weight)
	motes.global_position = at+Vector3.UP*3
	motes.emitting = sand>.2 or current in ["metro","hollow"]
	motes.color = Color("ed4f44" if current=="hollow" else ("e6c08b" if sand>.2 else "bdc79c"))
	if observer:
		return
	var rad := current=="metro" or (current=="chalk" and (at.distance_to(Vector3(-3158,at.y,-3672))<210 or at.x< -2900 and at.z< -5500))
	exposure = exposure+dt if rad else 0.
	if exposure>=12:
		exposure = 0
		world.game.damage(1)
