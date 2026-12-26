extends Node

const COMMANDS := ["give_res","grant_xp","spawn_wave","spawn_car","god"]
var game
var console


func _ready() -> void:
	if OS.is_debug_build():
		game = get_parent()
		console = get_node("/root/LimboConsole")
		for id in COMMANDS:
			console.register_command(Callable(self,id),id)


func _exit_tree() -> void:
	if is_instance_valid(console):
		for id in COMMANDS:
			console.unregister_command(id)


func give_res(id: String, amount: int) -> void:
	if id in InventoryState.RESOURCES and amount>0:
		game.bag.exchange({id:amount})


func grant_xp(amount: int) -> void:
	game.progress.gain(amount)


func spawn_wave() -> void:
	game.yard.defense.start_wave()


func spawn_car() -> void:
	if game.has_method("spawn_car"):
		game.spawn_car()
	else:
		console.info("Vehicle Bay unavailable")


func god() -> void:
	game.invincible = not game.invincible
