class_name Viewmodel
extends Node3D

# Held weapon presentation. Armory owns aim, hits and state; nothing here feeds back.
const HIP := Vector3(.185,-.229,-.245)
const HIP_TURN := Vector3(.046,.165,-.05)
const ADS := Vector3(0,-.193,-.125)
const ADS_TURN := Vector3(.03,0,0)
const LENS := 50.0
const SWAP := .24
const RELOAD := 1.1
const LASER := Color("ff3a1c")
const LASERS := ["ember"]
const LAYER := 1<<10
var game
var hands: HeldHands
var cell: Node3D
var cell_home: Vector3
var muzzle: Node3D
var flash: OmniLight3D
var glow: MeshInstance3D
var beam := Node3D.new()
var laser := false
var lamps := []
var aim := 0.0
var sprint := 0.0
var calm := 0.0
var push := 0.0
var push_speed := 0.0
var twist := 0.0
var sway := Vector2.ZERO
var stride := 0.0
var clock := 0.0
var reload_left := 0.0
var swap_left := 0.0
var beam_left := 0.0
var stow := 0.0
var shown := Vector4.ZERO
var last_look := Basis.IDENTITY


func setup(session) -> void:
	game = session
	name = "WeaponView"
	position = HIP
	beam.add_child(tube(.0045,Color("fff0e4"),9))
	beam.add_child(tube(.022,LASER,2.2,.3))
	var bounce := OmniLight3D.new()
	bounce.light_color = LASER
	bounce.omni_range = 3.5
	bounce.position.y = .485
	beam.add_child(bounce)
	beam.hide()
	game.add_child(beam)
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


# One pair of hands serves every held weapon.
func wear_hands() -> void:
	hands = HeldHands.new()
	if not hands.mount():
		hands.free()
		hands = null
		return
	var unit := WristPad.fit()
	if unit:
		hands.wear(unit)
	dress(hands)


func show_weapon(index: int, swapped: bool) -> void:
	if hands and hands.get_parent():
		hands.get_parent().remove_child(hands)
	for child in get_children():
		if child not in lamps:
			child.free()
	if lamps[0].get_parent()==null:
		for lamp in lamps:
			add_child(lamp)
	cell = null
	var root := Visuals.pivot(self,"VisualRoot")
	var spec: Dictionary = game.weapon
	laser = spec.id in LASERS
	var model := Visuals.mount(root,spec,["MuzzlePoint"])
	if model:
		cell = model.find_child("Cell",true,false)
		if cell:
			cell_home = cell.position
	else:
		game.yard.block(root,Vector3(.065,.08,.35+index*.05),Vector3(0,.09,0),Color("483f36"))
		game.yard.block(root,Vector3(.05,.08,.08),Vector3(0,.015,.09),Color("90593c"))
		Visuals.pivot(root,"MuzzlePoint",Vector3(0,.09,-.2-index*.025))
	muzzle = root.find_child("MuzzlePoint",true,false)
	flash = OmniLight3D.new()
	flash.light_color = LASER if laser else Color("ffb364")
	flash.omni_range = 3.5
	flash.light_energy = 0
	muzzle.add_child(flash)
	glow = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = .03
	ball.height = .06
	ball.material = light_paint(flash.light_color,7)
	glow.mesh = ball
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.hide()
	muzzle.add_child(glow)
	dress(root)
	if model:
		if not hands:
			wear_hands()
		if hands:
			root.add_child(hands)
	reset()
	swap_left = SWAP if swapped else 0.0


func _exit_tree() -> void:
	if hands and not hands.is_inside_tree():
		hands.queue_free()


func reset() -> void:
	reload_left = 0
	swap_left = 0
	push = 0
	push_speed = 0
	twist = 0
	aim = 0
	sprint = 0
	sway = Vector2.ZERO
	beam_left = 0
	beam.hide()
	stow = 0
	shown = Vector4.ZERO
	last_look = game.player.camera.global_basis if game.player.is_inside_tree() else Basis.IDENTITY
	place_reload(0,1)


func fire(finish: Vector3, soft: bool) -> void:
	reload_left = 0
	swap_left = 0
	calm = .45
	push_speed = 1.05 if soft else 1.7
	twist = randf_range(-.035,.035)
	flash.light_energy = 2.4
	glow.show()
	glow.scale = Vector3.ONE
	if not laser:
		return
	# Draw the already accepted shot; the hit was resolved before this call.
	var start := on_screen(muzzle.global_position)
	var span := finish-start
	if span.length()<.05:
		return
	beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,span.normalized())).scaled_local(Vector3(1,span.length(),1)),(start+finish)*.5)
	beam_left = .11
	beam.show()


func begin_reload() -> void:
	reload_left = RELOAD
	swap_left = 0


func _process(delta: float) -> void:
	clock += delta
	calm = maxf(0,calm-delta)
	var walker: FPSController = game.player
	var speed := Vector2(walker.velocity.x,walker.velocity.z).length() if walker.is_on_floor() else 0.0
	aim = ease_to(aim,1.0 if game.armory.aiming else 0.0,14,delta)
	var running: bool = walker.sprinting and speed>5 and not game.armory.aiming and calm<=0 and reload_left<=0
	sprint = ease_to(sprint,1.0 if running else 0.0,9,delta)
	# Trail the view slightly behind fast looks.
	var look := walker.camera.global_basis
	var moved := (last_look.inverse()*look).get_euler()
	last_look = look
	sway = (sway+Vector2(moved.y,moved.x)*.55).limit_length(.07)*exp(-11*delta)
	stride += speed*delta*1.9
	var hold := lerpf(1.0,.16,aim)
	var bob := Vector3(sin(stride)*.0075,-absf(cos(stride))*.009,0)*minf(speed/4.5,1.4)*hold
	bob += Vector3(sin(clock*.9)*.0014,sin(clock*1.7)*.0021,0)*hold
	# Damped spring: sharp shove, then a heavier settle.
	# Exact damped oscillator for the same 430/30 spring, stable through a long render frame.
	var omega := sqrt(205.0)
	var angle := omega*delta
	var decay := exp(-15.0*delta)
	var cosine := cos(angle)
	var sine := sin(angle)/omega
	var old_push := push
	var old_speed := push_speed
	push = decay*(old_push*cosine+(old_speed+15.0*old_push)*sine)
	push_speed = decay*(old_speed*cosine-(15.0*old_speed+430.0*old_push)*sine)
	twist *= exp(-9*delta)
	reload_left = maxf(0,reload_left-delta)
	swap_left = maxf(0,swap_left-delta)
	var tilt := place_reload(1-reload_left/RELOAD if reload_left>0 else 0.0,1-exp(-34*delta))
	# Lower the weapon while placing yard pieces or driving.
	stow = ease_to(stow,1.0 if game.yard.selected>=0 or game.car.driving or game.wrist.up() else 0.0,11,delta)
	var drop := maxf(smoothstep(0,1,swap_left/SWAP),stow)
	position = HIP.lerp(ADS,aim)+bob+Vector3(-sway.x*.5,sway.y*.4,push*lerpf(1,.6,aim))
	position += Vector3(-.005,-.02,-.135)*tilt+Vector3(0,-.3,.08)*drop+Vector3(.02,-.015,-.12)*sprint
	rotation = HIP_TURN.lerp(ADS_TURN,aim)+Vector3(sway.y,sway.x,-sway.x*.8)*hold
	rotation += Vector3(push*lerpf(1.5,.5,aim),0,twist*lerpf(1,.4,aim))
	rotation += Vector3(.16,-.1,-.42)*tilt+Vector3(-.75,.1,0)*drop+Vector3(-.22,.62,.12)*sprint
	flash.light_energy = move_toward(flash.light_energy,0,delta*30)
	glow.scale *= exp(-26*delta)
	glow.visible = glow.scale.x>.08
	beam_left = maxf(0,beam_left-delta)
	beam.visible = beam_left>0
	if beam.visible:
		var fade := beam_left/.11
		for part in beam.get_children():
			if part is OmniLight3D:
				part.light_energy = 1.8*fade
			else:
				part.scale = Vector3(fade,1,fade)


# Pull the spent cell clear, bring it back and return to the handguard.
# Easing the shown pose keeps a shot that cuts the reload short from snapping.
func place_reload(phase: float, ease_by: float) -> float:
	var reach := smoothstep(0,.2,phase)*(1-smoothstep(.74,.96,phase))
	var clear := smoothstep(.24,.32,phase)*(1-smoothstep(.6,.68,phase))
	var away := smoothstep(.29,.44,phase)*(1-smoothstep(.47,.63,phase))
	var seat := smoothstep(.66,.69,phase)*(1-smoothstep(.69,.78,phase))
	shown = shown.lerp(Vector4(reach,clear,away,seat),ease_by)
	var travel := Vector3(-.07,.01,.01)*shown.y+Vector3(-.12,-.23,.06)*shown.z
	if cell:
		cell.position = cell_home+cell.get_parent().transform.basis.inverse()*travel
	if hands:
		hands.support(shown.x,travel)
	return shown.x-.25*shown.w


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


static func light_paint(color: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(color*energy,alpha)
	if alpha<1:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return paint


static func tube(radius: float, color: Color, energy: float, alpha := 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 1
	mesh.radial_segments = 10
	mesh.material = light_paint(color,energy,alpha)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
