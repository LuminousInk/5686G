extends Marker3D

# A sector can cover a kilometre. Instantiate the furnished shell only on the
# final approach to the door. The anchor outlives a removed or saved-open door.
const ENTRY := {
	"blast_bunker":Vector3(0,3.15,6.71), "mart_shell":Vector3(0,3.2,32.71),
	"vault25_door":Vector3(0,1.2,-1.79), "corporate_vault":Vector3(5.5,5.25,9.71),
	"reactor_control":Vector3(0,1.93,6.21)}
var game
var key: String
var room: Node3D
var path: String
var requested := false


func _ready() -> void:
	add_to_group(&"room_approach")
	path = "res://interiors/"+key+".tscn"
	check()


func _physics_process(_delta: float) -> void:
	check()


func check() -> void:
	var viewer: Vector3 = game.car.position if game.car.driving else game.player.position
	var distance := viewer.distance_to(to_global(ENTRY[key]))
	if not requested:
		if distance>110 and key!="reactor_control":
			return
		if ResourceLoader.load_threaded_request(path,"PackedScene")!=OK:
			set_physics_process(false)
			return
		requested = true
	if distance>58 and key!="reactor_control":
		return
	if distance>42 and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	requested = false
	set_physics_process(false)
	if not scene:
		return
	room = scene.instantiate()
	add_child(room)
	preload("res://interiors/furnish.gd").new().install(game,room,key)


func _exit_tree() -> void:
	if requested:
		ResourceLoader.load_threaded_get(path)
