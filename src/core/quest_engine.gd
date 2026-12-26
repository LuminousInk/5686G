class_name QuestEngine
extends RefCounted

var stage := ""
var flags := {}
var reputation := {}
var transitions := {}
var history := []
var objectives := {}


func setup(spec: Dictionary) -> void:
	stage = spec.initial_stage
	for step in spec.stages:
		objectives[step.id] = step.objective
	for edge in spec.transitions:
		transitions[edge.id] = edge


func available(id: String) -> bool:
	if not transitions.has(id) or transitions[id].from != stage:
		return false
	for flag in transitions[id].requires:
		if not flags.has(flag):
			return false
	return true


func advance(id: String, bag: InventoryState) -> bool:
	if not available(id):
		return false
	var edge: Dictionary = transitions[id]
	if not bag.exchange({"caps":int(edge.reward.caps)}):
		return false
	stage = edge.to
	history.append(id)
	for flag in edge.set_flags:
		flags[flag] = true
	for faction in edge.reward.reputation:
		reputation[faction] = reputation.get(faction,0)+int(edge.reward.reputation[faction])
	return true
