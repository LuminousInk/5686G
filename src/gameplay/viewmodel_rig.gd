class_name ViewmodelRig
extends Node3D

# Held weapon motion: separate springs for shove, pitch and roll, plus aim, bob and look lag.
# Armory owns shots, hits and state. Nothing here feeds back into them.
const LENS := 50.0
const SWAP := .24
const RELOAD := 1.1
const HOLSTER := .22
const LAYER := 1<<10
const Kit = preload("res://gameplay/weapon_kit.gd")
const Grip = preload("res://gameplay/weapon_grip.gd")
var game
var muzzle: Node3D
var hands: Skeleton3D
var outfit := Vector2i(-1,-1)
var hip := Vector3.ZERO
var ads := Vector3.ZERO
var long_gun := false
var sighted := false
var lamps := []
var aim := 0.0
var sprint := 0.0
var shove := Vector2.ZERO
var snap := Vector2.ZERO
var roll := Vector2.ZERO
var sway := Vector2.ZERO
var stride := 0.0
var clock := 0.0
var calm := 0.0
var reload_left := 0.0
var reload_duration := RELOAD
var loading := 0
var swap_left := 0.0
var stow := 0.0
var last_look := Basis.IDENTITY
var weight: GunMotion


func setup(session) -> void:
	game = session
	name = "WeaponView"
	weight = GunMotion.new(game)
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


# Archive art is absent. Reuse one pair of hands across the issued kit.
func show_kit(swapped: bool) -> void:
	var previous := get_node_or_null("VisualRoot")
	if previous:
		previous.free()
	var root := Visuals.pivot(self,"VisualRoot")
	var fit: Dictionary = Kit.KITS.get(game.weapon.id,{})
	var model := Kit.mount(root,fit,true) if fit else null
	sighted = model!=null
	if model:
		hip = fit.hip
		ads = Kit.aimed(fit)
		long_gun = fit.prop!="pistol"
		muzzle = root.get_node("MuzzlePoint")
		var profile: Dictionary = game.convoy.profile
		var look := Vector2i(profile.get("body",ConvoyState.DEFAULT.body),profile.get("dye",ConvoyState.DEFAULT.dye))
		if hands and outfit!=look:
			hands.free()
		if not hands:
			outfit = look
			hands = Grip.mount(self,profile)
			if hands:
				dress(hands)
		if hands:
			Grip.pose(hands,model.transform*Kit.MARKS[fit.prop].support,not long_gun)
			hands.show()
	else:
		# A stripped build still needs a valid effect origin. Never show stale hands.
		if hands:
			hands.hide()
		hip = Vector3(.18,-.2,-.35)
		ads = Vector3(0,-.07,-.33)
		long_gun = false
		muzzle = Visuals.pivot(root,"MuzzlePoint",Vector3(0,.05,-.2))
	dress(root)
	reset()
	swap_left = SWAP if swapped else 0.0


func reset() -> void:
	reload_left = 0
	swap_left = 0
	stow = 1.0 if game.armory.holstered() else 0.0
	visible = stow<1
	aim = 0
	sprint = 0
	for id in ["shove","snap","roll","sway"]:
		set(id,Vector2.ZERO)
	last_look = game.player.camera.global_basis if game.player.is_inside_tree() else Basis.IDENTITY
	position = hip
	weight.carry(Feel.guns.get(game.weapon.id,{}))


func fire(soft: bool, spec: Dictionary) -> void:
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
	# Same existing presentation pace as the authored view; seating() stays unchanged.
	var pace: float = (18-game.progress.bonus("reload"))/18.0
	reload_duration = RELOAD*pace
	reload_left = reload_duration
	loading = taken
	swap_left = 0


func seating() -> float:
	return RELOAD*.66


# Rounds still in the hand. The bag moved them already; the counter waits for the magazine to seat.
func unseated() -> int:
	return loading if reload_left>reload_duration*.34 else 0


func _process(delta: float) -> void:
	clock += delta
	calm = maxf(0,calm-delta)
	var tune := Feel.live
	var walker: FPSController = game.player
	var grounded := walker.is_on_floor()
	var speed := Vector2(walker.velocity.x,walker.velocity.z).length() if grounded else 0.0
	aim = ease_to(aim,1.0 if game.armory.aiming else 0.0,tune.ads_speed*weight.pace(),delta)
	weight.step(delta,aim)
	var running: bool = walker.sprinting and speed>5 and not game.armory.aiming and calm<=0 and reload_left<=0
	sprint = ease_to(sprint,1.0 if running else 0.0,9,delta)
	# Trail the view slightly behind fast looks.
	var look := walker.camera.global_basis
	var moved := (last_look.inverse()*look).get_euler()
	last_look = look
	sway = (sway+Vector2(moved.y,moved.x)*.6*tune.sway*weight.mass).limit_length(.08)*exp(-11*weight.pace()*delta)
	stride = walker.stride*PI+PI*.5
	var hold := lerpf(1.0,.14,aim)
	var bob := Vector3(sin(stride)*.005,-absf(cos(stride))*.0075,0)*weight.gait()*hold*tune.bob
	bob += Vector3(sin(clock*.9)*.0014,sin(clock*1.7)*.0021,0)*hold
	shove = Feel.spring(shove,430,30,delta)
	snap = Feel.spring(snap,310,23,delta)
	roll = Feel.spring(roll,260,18,delta)
	reload_left = maxf(0,reload_left-delta)
	swap_left = maxf(0,swap_left-delta)
	var away: bool = game.armory.holstered()
	stow = move_toward(stow,1.0 if away else 0.0,delta/HOLSTER)
	visible = stow<1
	pose(bob,hold)
	lamps[0].light_energy = lerpf(2.0,4.6,aim)
	follow()


func pose(bob: Vector3, hold: float) -> void:
	var phase := 1-reload_left/reload_duration if reload_left>0 else 0.0
	var tilt := smoothstep(0,.2,phase)*(1-smoothstep(.76,1,phase))
	var seat := smoothstep(.62,.66,phase)*(1-smoothstep(.66,.78,phase))
	var drop := smoothstep(0,1,maxf(swap_left/SWAP,stow))
	var turn := Vector3(.046,.165,-.05) if long_gun else Vector3(.01,.05,-.02)
	position = hip.lerp(ads,aim)+bob+weight.at+Vector3(-sway.x*.5,sway.y*.4,shove.x*lerpf(1,.6,aim))
	position += Vector3(-.01,-.05+.018*seat,.03)*tilt+Vector3(0,-.3,.08)*drop+Vector3(.02,-.03,-.03)*sprint
	rotation = turn.lerp(Vector3.ZERO,aim)+weight.turn+Vector3(sway.y,sway.x,-sway.x*.8)*hold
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
