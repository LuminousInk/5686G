class_name ViewmodelRig
extends Node3D

# Held weapon motion: separate springs for shove, pitch and roll, plus aim, bob and look lag.
# Armory owns shots, hits and state. Nothing here feeds back into them.
const LENS := 50.0
const SWAP := .24
const RELOAD := 1.1
const HOLSTER := .22
const LAYER := 1<<10
# The authored rifle is posed by its stock instead of its centre.
const LONG_HIP := Vector3(.185,-.229,-.245)
const LONG_ADS := Vector3(0,-.181,-.335)
var game
var muzzle: Node3D
var hip := Vector3.ZERO
var ads := Vector3.ZERO
var long_gun := false
var lamps := []
var foreground
var aim := 0.0
var sprint := 0.0
var shove := Vector2.ZERO
var snap := Vector2.ZERO
var roll := Vector2.ZERO
var landing := Vector2.ZERO
var sway := Vector2.ZERO
var stride := 0.0
var clock := 0.0
var calm := 0.0
var reload_left := 0.0
var loading := 0
var swap_left := 0.0
var stow := 0.0
var fall := 0.0
var last_look := Basis.IDENTITY


func setup(session) -> void:
	game = session
	name = "WeaponView"
	# A private key and rim keep the weapon readable without lighting the yard.
	for spec in [[Vector3(-.5,.55,.35),Color("ffe2bd"),2.0,.12],[Vector3(.55,.35,-.5),Color("bcd4e6"),.7,.04]]:
		var lamp := OmniLight3D.new()
		lamp.position = spec[0]
		lamp.light_color = spec[1]
		lamp.light_energy = spec[2]
		lamp.light_specular = spec[3]
		lamp.omni_range = 2.2
		lamp.light_cull_mask = LAYER
		lamp.light_bake_mode = Light3D.BAKE_DISABLED
		lamps.append(lamp)
		add_child(lamp)


# A fresh weapon was built under this rig.
func adopt(root: Node3D, tip: Node3D, authored: bool, swapped: bool) -> void:
	muzzle = tip
	long_gun = authored and root.find_child("Cell",true,false)!=null
	if long_gun:
		hip = LONG_HIP
		ads = LONG_ADS
	elif root.get_meta("long_profile",false):
		long_gun = true
	if root.has_meta("long_profile") and DisplayServer.get_name()!="headless":
		if not foreground:
			foreground = preload("res://gameplay/foreground.gd").new()
			add_child(foreground)
			foreground.setup(self,LENS)
		tip.reparent(self,true)
		foreground.mount(root)
	else:
		dress(root)
	reset()
	swap_left = SWAP if swapped else 0.0


func clear() -> void:
	if foreground:
		foreground.clear()
	for child in get_children():
		if child not in lamps and child!=foreground:
			child.free()


func reset() -> void:
	reload_left = 0
	swap_left = 0
	stow = 0
	aim = 0
	sprint = 0
	fall = 0
	for id in ["shove","snap","roll","landing","sway"]:
		set(id,Vector2.ZERO)
	last_look = game.player.camera.global_basis if game.player.is_inside_tree() else Basis.IDENTITY
	position = hip
	if foreground:
		foreground.align(transform,aim)


func fire(soft: bool, spec: Dictionary) -> void:
	if foreground and foreground.visible:
		foreground.ignite(muzzle.position,Color(String(spec.tracer)))
	reload_left = 0
	swap_left = 0
	calm = .45
	var hard: float = (.5 if soft else 1.0)*Feel.live.recoil
	shove.y += 2.5*hard*spec.kick
	snap.y += 3.4*hard*spec.snap
	roll.y += randf_range(-1,1)*2.6*hard*spec.roll*Feel.live.roll
	# Never let a burst push the stock through the eye.
	shove.y = minf(shove.y,4.2)
	snap.y = minf(snap.y,6.5)


func begin_reload(taken := 0) -> void:
	reload_left = RELOAD
	loading = taken
	swap_left = 0


# Rounds still in the hand. The bag moved them already; the counter waits for the magazine to seat.
func unseated() -> int:
	return loading if reload_left>RELOAD*.34 else 0


func _process(delta: float) -> void:
	clock += delta
	calm = maxf(0,calm-delta)
	var tune := Feel.live
	var walker: FPSController = game.player
	var grounded := walker.is_on_floor()
	var speed := Vector2(walker.velocity.x,walker.velocity.z).length() if grounded else 0.0
	if grounded and fall<-2.5:
		landing.y -= minf(1.5,-fall*.16)
	fall = 0.0 if grounded else walker.velocity.y
	aim = ease_to(aim,1.0 if game.armory.aiming else 0.0,tune.ads_speed,delta)
	var running: bool = walker.sprinting and speed>5 and not game.armory.aiming and calm<=0 and reload_left<=0
	sprint = ease_to(sprint,1.0 if running else 0.0,9,delta)
	# Trail the view slightly behind fast looks.
	var look := walker.camera.global_basis
	var moved := (last_look.inverse()*look).get_euler()
	last_look = look
	sway = (sway+Vector2(moved.y,moved.x)*.6*tune.sway).limit_length(.08)*exp(-11*delta)
	stride += speed*delta*1.9
	var hold := lerpf(1.0,.14,aim)
	var bob := Vector3(sin(stride)*.0085,-absf(cos(stride))*.0105,0)*minf(speed/4.5,1.4)*hold*tune.bob
	bob += Vector3(sin(clock*.9)*.0014,sin(clock*1.7)*.0021,0)*hold
	shove = Feel.spring(shove,430,30,delta)
	snap = Feel.spring(snap,310,23,delta)
	roll = Feel.spring(roll,260,18,delta)
	landing = Feel.spring(landing,190,20,delta)
	reload_left = maxf(0,reload_left-delta)
	swap_left = maxf(0,swap_left-delta)
	var away: bool = game.yard.selected>=0 or game.car.driving or game.pad.tab>=0 or game.conversation.portrait.priority>0
	stow = move_toward(stow,1.0 if away else 0.0,delta/HOLSTER)
	visible = stow<1
	pose(bob,hold)
	if foreground:
		foreground.align(transform,aim,delta)
	lamps[0].light_energy = lerpf(2.0,4.6,aim)
	follow()


func pose(bob: Vector3, hold: float) -> void:
	var phase := 1-reload_left/RELOAD if reload_left>0 else 0.0
	var tilt := smoothstep(0,.2,phase)*(1-smoothstep(.76,1,phase))
	var seat := smoothstep(.62,.66,phase)*(1-smoothstep(.66,.78,phase))
	var drop := smoothstep(0,1,maxf(swap_left/SWAP,stow))
	var turn := Vector3(.046,.165,-.05) if long_gun else Vector3(.01,.05,-.02)
	position = hip.lerp(ads,aim)+bob+Vector3(-sway.x*.5,sway.y*.4+landing.x,shove.x*lerpf(1,.6,aim))
	position += Vector3(-.01,-.05+.018*seat,.03)*tilt+Vector3(0,-.3,.08)*drop+Vector3(.02,-.03,-.03)*sprint
	rotation = turn.lerp(Vector3.ZERO,aim)+Vector3(sway.y,sway.x,-sway.x*.8)*hold
	rotation += Vector3(snap.x*lerpf(1.0,.32,aim),-roll.x*.12,roll.x*lerpf(1,.35,aim))
	rotation += Vector3(.3-.07*seat,-.12,-.5)*tilt+Vector3(-.75,.1,0)*drop+Vector3(-.22,.62,.12)*sprint


# While a talk camera eases in or out, the weapon stays with the eye.
func follow() -> void:
	var talk: Camera3D = game.conversation.camera
	if talk.current and not game.car.driving:
		global_transform = talk.global_transform*Transform3D(basis,position)


# Held art uses its own lens, so convert a point on it to the world lens.
func on_screen(point: Vector3) -> Vector3:
	var eye: Camera3D = game.player.camera
	var local := eye.global_transform.affine_inverse()*point
	var ratio := tan(deg_to_rad(eye.fov*.5))/tan(deg_to_rad(LENS*.5))
	return eye.global_transform*Vector3(local.x*ratio,local.y*ratio,local.z)


# Draw the held art over nearby walls instead of letting it cut through them.
static func dress(root: Node3D) -> void:
	for mesh: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		mesh.layers = LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.get_surface_override_material_count():
			var paint := mesh.get_active_material(i)
			if paint is BaseMaterial3D:
				paint = paint.duplicate()
				paint.use_z_clip_scale = true
				paint.z_clip_scale = .3
				paint.use_fov_override = true
				paint.fov_override = LENS
				if mesh.material_override:
					mesh.material_override = paint
				else:
					mesh.set_surface_override_material(i,paint)


static func ease_to(value: float, target: float, rate: float, delta: float) -> float:
	var next := lerpf(value,target,1-exp(-rate*delta))
	return target if absf(next-target)<.002 else next
