extends "res://gameplay/build_aim.gd"

# The tool in hand: place, edit or wire. Reads the build keys.
const TOOLS := {KEY_Q:"left",KEY_E:"right",KEY_LEFT:"prev",KEY_RIGHT:"next",KEY_UP:"group_up",KEY_DOWN:"group_down",KEY_5:"edit",KEY_T:"snap",
	KEY_R:"move",KEY_C:"store",KEY_X:"scrap",KEY_F:"repair",KEY_Z:"undo",KEY_Y:"wire",KEY_PAGEUP:"far",KEY_PAGEDOWN:"near",KEY_ENTER:"act",KEY_G:"mend"}
var tool := "place"
var target := Vector3.INF
var burden := 0
var rest := 0


func pick(id: String, fresh := false) -> void:
	if fresh:
		turn = BuildBook.angle(snappedf(rad_to_deg(game.player.rotation.y),90))
	set_tool("place")
	yard.ghost.show_piece(id)
	stuck = Vector3.INF
	at = Vector3.INF


func set_tool(next: String) -> void:
	tool = next
	pull = false
	target = Vector3.INF
	beat = 0
	yard.grid.selected = Vector3.INF
	yard.ghost.clear()


func leave() -> void:
	set_tool("place")
	yard.wire.rest()


# Put a lifted piece back exactly where it stood.
func drop() -> void:
	if carried():
		var body: StaticBody3D = yard.placed[carry]
		body.show()
		body.collision_layer = 1
		carry = Vector3.INF
		yard.support.stale = true
		set_tool("edit")


func forget(point: Vector3) -> void:
	if point==carry:
		carry = Vector3.INF
		if yard.selected>=0:
			set_tool("edit")
	if point==target:
		target = Vector3.INF
		yard.ghost.mark(null)


func lift(point: Vector3) -> void:
	var body: StaticBody3D = yard.placed[point]
	set_tool("place")
	carry = point
	yard.support.stale = true
	body.hide()
	body.collision_layer = 0
	turn = body.get_meta("turn")
	yard.selected = yard.IDS.find(body.get_meta("piece"))
	yard.last = yard.selected
	stuck = point
	yard.ghost.show_piece(current())
	yard.feel.lift()


func update(commit := false) -> bool:
	match tool:
		"edit":
			look()
			if commit and target!=Vector3.INF:
				lift(target)
				return true
			if commit:
				yard.feel.refuse("Aim at a piece")
			return false
		"wire":
			yard.hint = yard.wire.describe()
			if commit:
				yard.grid.wire_action()
			return false
	beat += 1
	if commit or beat%3==1:
		solve()
	elif not snapped and at!=Vector3.INF:
		follow()
	var id := current()
	if at==Vector3.INF:
		yard.ghost.hide()
		yard.hint = "Aim at ground"
		if commit:
			yard.feel.refuse("Aim at ground")
		return false
	# A plan that would close around the player only fills the view, so ask for room instead.
	if BuildKits.has(id) and surrounds(id):
		problem = "Step back to fit it"
		yard.ghost.hide()
	else:
		yard.ghost.aim(at if snapped else flow,angle,problem.is_empty())
	yard.hint = problem if problem else ("Click to place" if not carried() else "Click to set down")
	if problem.is_empty() and yard.defense.on_lane(at):
		yard.hint += "\nOn an attack lane"
	rest = maxi(0,rest-1)
	if not commit and not (pull and rest==0 and snapped and problem.is_empty() and not carried() and not BuildKits.has(id) and crosses(id)):
		return false
	if problem:
		yard.feel.refuse(problem)
		return false
	beat = 0
	if carried():
		var from := carry
		var to := at
		yard.support.refresh()
		carry = Vector3.INF
		yard.edit.move(from,to,angle)
		set_tool("edit")
		return true
	var done: bool = yard.place(id,at,angle)
	stuck = Vector3.INF
	rest = 6
	if done and BuildBook.RUNS.has(id):
		turn = angle
	pull = commit or pull
	return done


func surrounds(id: String) -> bool:
	var local: Vector3 = (game.player.position-at).rotated(Vector3.UP,-deg_to_rad(angle))
	var size: Vector3 = BuildBook.SIZE[id]
	return absf(local.x)<size.x*.5+.6 and absf(local.z)<size.z*.5+.6


# Is the eye on the very spot this piece would fill, with nothing nearer in the way?
func crosses(id: String) -> bool:
	var eye: Camera3D = game.player.camera
	var into := Transform3D(Basis(Vector3.UP,deg_to_rad(angle)),at).affine_inverse()
	var size: Vector3 = BuildBook.SIZE[id]
	var from := into*eye.global_position
	var hit = AABB(Vector3(-size.x*.5,0,-size.z*.5),size).intersects_segment(from,into*(eye.global_position-eye.global_basis.z*REACH))
	if hit==null:
		return false
	var first: Dictionary = game.ray(eye.global_position,eye.global_position-eye.global_basis.z*REACH,[game.player.get_rid()])
	return first.is_empty() or eye.global_position.distance_to(first.position)>from.distance_to(hit)-.05


func look() -> void:
	var body = yard.piece()
	var now: Vector3 = body.get_meta("at") if body else Vector3.INF
	var fresh: bool = now!=target or yard.support.stale
	target = now
	yard.ghost.mark(body)
	if not body:
		yard.hint = "Aim at a piece"
		return
	var spec: Dictionary = yard.specs[body.get_meta("piece")]
	yard.hint = "%s   %d/%d" % [spec.name,body.get_meta("hp"),spec.max_hp]
	if fresh:
		yard.support.refresh()
		burden = yard.support.burden(target)
	if burden>0:
		yard.hint += "\n%d resting on it" % burden


func rotate(way: int) -> void:
	var step := 15.0
	if snapped:
		step = 90.0 if current() in BuildBook.DECKS or current() in ["stairs","kit_shack"] else 180.0
	turn = BuildBook.angle(turn+way*step)
	beat = 0
	yard.feel.tick()


func scroll(way: int, whole_group := false) -> void:
	var id := current()
	var group := BuildBook.group_of(id)
	var list: Array = BuildBook.GROUPS[group][1]
	if whole_group:
		choose(BuildBook.GROUPS[posmod(group+way,BuildBook.GROUPS.size())][1][0])
	else:
		choose(list[posmod(list.find(id)+way,list.size())])


func choose(id: String) -> void:
	yard.select(yard.IDS.find(id))
	yard.feel.tick()


# Returns true when building owns the event.
func input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		pull = false
	if event is InputEventMouseButton and event.pressed:
		var way: int = {MOUSE_BUTTON_WHEEL_UP:-1,MOUSE_BUTTON_WHEEL_DOWN:1}.get(event.button_index,0)
		if way and event.shift_pressed:
			rotate(way)
		elif way and event.ctrl_pressed:
			act("near" if way>0 else "far")
		elif way:
			scroll(way)
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			act("edit")
		elif event.button_index==MOUSE_BUTTON_LEFT:
			act("act")
		else:
			return false
		return true
	if not (event is InputEventKey and event.pressed) or (event.echo and event.physical_keycode not in [KEY_Q,KEY_E,KEY_LEFT,KEY_RIGHT]):
		return false
	var code: int = event.physical_keycode
	if code==KEY_6:
		choose(BuildBook.GROUPS[4][1][0])
		return true
	if code>=KEY_1 and code<=KEY_4:
		choose(BuildBook.GROUPS[code-KEY_1][1][0])
		return true
	if not TOOLS.has(code):
		return false
	act(TOOLS[code])
	return true


func act(what: String) -> void:
	match what:
		"left": rotate(1)
		"right": rotate(-1)
		"prev": scroll(-1)
		"next": scroll(1)
		"group_up": scroll(-1,true)
		"group_down": scroll(1,true)
		"near": hold = maxf(2.5,hold-.75)
		"far": hold = minf(REACH,hold+.75)
		"act": yard.preview(true)
		"undo": yard.edit.undo()
		"mend": yard.edit.mend()
		"snap":
			free = not free
			beat = 0
			game.notify("Free placement" if free else "Snap placement")
		"edit":
			if carried():
				drop()
			elif tool=="edit":
				pick(current())
			else:
				set_tool("edit")
		"wire":
			if tool!="wire":
				drop()
				set_tool("wire")
			else:
				yard.grid.wire_action()
		"move","store","scrap","repair":
			if tool!="edit":
				drop()
				set_tool("edit")
			look()
			if target==Vector3.INF:
				yard.feel.refuse("Aim at a piece")
			elif what=="move":
				lift(target)
			else:
				yard.edit.call(what,target)


# Escape steps back one tool at a time.
func back() -> void:
	if carried():
		drop()
	elif tool=="wire" and yard.grid.selected!=Vector3.INF:
		yard.grid.selected = Vector3.INF
	elif tool!="place":
		pick(current())
	else:
		yard.select(-1)
