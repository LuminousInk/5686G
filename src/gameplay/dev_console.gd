extends Node

const COMMANDS := ["give_res","grant_xp","spawn_wave","spawn_car","god","storm","storm_at","storm_off","yard_built"]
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


# The whole yard finished, on its own save.
func yard_built() -> void:
	game.notify(YardShow.raise(game))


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


# storm: the whole thing from the horizon, raiders and all. storm_at 0: the moment it hits. storm_off: gone, dust and all.
func storm() -> void:
	game.storm.settle()
	game.storm.begin(Weather.LEAD,true)


func storm_at(seconds: float) -> void:
	game.storm.seek(seconds)


func storm_off() -> void:
	game.storm.settle(false)
	if game.storm.land:
		game.storm.land.show_dust(0,false)
