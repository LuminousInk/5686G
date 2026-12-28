extends Node

# Stands in for an enemy's Brain, so every gun, blast and turret that calls game.hurt also works on cars.
var car: RoadCar
var spec := {}
var stagger := 0
var bulk := 1.0
# No weakness that comes and goes: a car takes what it is given.
var open := 1.0
var melee := false
var volley := 0
var clock := 0
var cooldown := 0
var flash
var flash_until := 0


func hurt(remaining: int) -> void:
	car.wounded(remaining)


func act() -> bool:
	return true


func attack(_interval: int) -> void:
	pass


func enter(_id: String) -> void:
	pass


func face(_point: Vector3) -> void:
	pass
