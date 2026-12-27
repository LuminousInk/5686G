class_name Viewmodel
extends Node3D

# Held weapon presentation. Armory owns aim, hits and state; nothing here feeds back.
const HIP := Vector3(.185,-.229,-.245)
const HIP_TURN := Vector3(.046,.165,-.05)
const ADS := Vector3(0,-.163,-.235)
const ADS_TURN := Vector3.ZERO
# Height of the sight line over the weapon root.
const SIGHT := .163
const LENS := 50.0
const SWAP := .24
const RELOAD := 1.1
const SEATED := .66
const HOLSTER := .24
const LASER := Color("ff3a1c")
const LASERS := ["ember"]
const LAYER := 1<<10
var game
var hands: HeldHands
var cell: Node3D
var cell_home: Vector3
var muzzle: Node3D
var shot := ShotFx.new()
var laser := false
var sighted := false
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
var loading := 0
var swap_left := 0.0
var stow := 0.0
var shown := Vector4.ZERO
var last_look := Basis.IDENTITY


func setup(session) -> void:
	game = session
	name = "WeaponView"
	position = HIP
	game.add_child(shot)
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
	sighted = false
	var root := Visuals.pivot(self,"VisualRoot")
	var spec: Dictionary = game.weapon
	laser = spec.id in LASERS
	var model := Visuals.mount(root,spec,["MuzzlePoint"])
	if model:
		cell = model.find_child("Cell",true,false)
		if cell:
			cell_home = cell.position
			irons(root)
	else:
		game.yard.block(root,Vector3(.065,.08,.35+index*.05),Vector3(0,.09,0),Color("483f36"))
		game.yard.block(root,Vector3(.05,.08,.08),Vector3(0,.015,.09),Color("90593c"))
		Visuals.pivot(root,"MuzzlePoint",Vector3(0,.09,-.2-index*.025))
	muzzle = root.find_child("MuzzlePoint",true,false)
	shot.arm(muzzle,LASER if laser else Color("ffb364"))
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
	shot.clear()
	stow = 0
	shown = Vector4.ZERO
	last_look = game.player.camera.global_basis if game.player.is_inside_tree() else Basis.IDENTITY
	place_reload(0,1)


func fire(finish: Vector3, soft: bool) -> void:
	reload_left = 0
	swap_left = 0
	calm = .45
	push_speed = 1.7 if soft else 2.7
	twist = randf_range(-.05,.05)
	# Draw the already accepted shot; the hit was resolved before this call.
	shot.fire(on_screen(muzzle.global_position),finish,laser)


func begin_reload(taken := 0) -> void:
	reload_left = RELOAD
	loading = taken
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
	var away: bool = game.yard.selected>=0 or game.car.driving or game.wrist.up() or game.wrist.lift>.2 or game.conversation.portrait.priority>0
	stow = move_toward(stow,1.0 if away else 0.0,delta/HOLSTER)
	visible = stow<1
	var drop := smoothstep(0,1,maxf(swap_left/SWAP,stow))
	position = HIP.lerp(ADS,aim)+bob+Vector3(-sway.x*.5,sway.y*.4,push*lerpf(1,.6,aim))
	position += Vector3(-.005,-.02,-.135)*tilt+Vector3(0,-.3,.08)*drop+Vector3(.02,-.015,-.12)*sprint
	rotation = HIP_TURN.lerp(ADS_TURN,aim)+Vector3(sway.y,sway.x,-sway.x*.8)*hold
	rotation += Vector3(push*lerpf(2.1,.7,aim),0,twist*lerpf(1,.4,aim))
	rotation += Vector3(.16,-.1,-.42)*tilt+Vector3(-.75,.1,0)*drop+Vector3(-.22,.62,.12)*sprint
	# The back of the receiver faces the eye when aiming, so lift the key a little.
	lamps[0].light_energy = lerpf(2.0,4.6,aim)
	lamps[0].light_specular = lerpf(.12,.34,aim)
	shot.tick(delta)
	follow()


# Rear peep and front post, set so the post tip rests on the middle of the view.
func irons(root: Node3D) -> void:
	sighted = true
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("2b2926")
	steel.metallic = .55
	steel.roughness = .6
	HeldHands.worn(steel,Vector3.ONE*9)
	var ring := TorusMesh.new()
	ring.inner_radius = .0112
	ring.outer_radius = .0134
	ring.rings = 40
	ring.ring_segments = 10
	# Each row is a part, its place and its paint; the feet sink a little into the receiver.
	for row in [[slab(.022,.006,.030),Vector3(0,.1425,-.03),steel],[slab(.006,.010,.0045),Vector3(0,.1465,-.03),steel],[ring,Vector3(0,SIGHT,-.03),steel],
			[slab(.026,.007,.034),Vector3(0,.142,-.505),steel],[slab(.0036,SIGHT-.143,.005),Vector3(0,(SIGHT+.143)*.5,-.505),steel],
			[slab(.0034,.0046,.0006),Vector3(0,SIGHT-.0024,-.5022),light_paint(HudArt.INK,1.7)],
			[slab(.0026,.021,.018),Vector3(-.0125,.1535,-.505),steel],[slab(.0026,.021,.018),Vector3(.0125,.1535,-.505),steel]]:
		var part := MeshInstance3D.new()
		part.mesh = row[0]
		part.material_override = row[2]
		part.position = row[1]
		if row[0]==ring:
			part.rotation.x = PI/2
		root.add_child(part)


static func slab(x: float, y: float, z: float) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = Vector3(x,y,z)
	return box


# Rounds still in the hand. The bag moved them already; the counter waits for the cell to seat.
func unseated() -> int:
	return loading if reload_left>RELOAD*(1-SEATED) else 0


# While a talk camera eases in or out, the weapon stays with the eye.
func follow() -> void:
	var talk: Camera3D = game.conversation.camera
	if talk.current:
		global_transform = talk.global_transform*Transform3D(basis,position)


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
