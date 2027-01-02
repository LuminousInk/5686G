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


func advance(id: String, bag: InventoryState, pilot_rewire_cost := 0) -> bool:
	if not available(id):
		return false
	var edge: Dictionary = transitions[id]
	var changes := {"caps":int(edge.reward.caps)}
	# Only the exact live pilot rewire may combine its material price with
	# the cap reward. Historical replay and all unrelated edges use default 0.
	if pilot_rewire_cost!=0:
		var cost = edge.get("cost",{})
		if id!="pilot_rewire" or pilot_rewire_cost not in [3,6] or edge.from!="report" or edge.to!="both_running" or not SaveManager.exact(cost,["circuitry"]) or not SaveManager.integer(cost.circuitry,3,3) or not SaveManager.integer(edge.reward.caps,30,30) or not edge.get("items",{}).is_empty():
			return false
		changes.circuitry = -pilot_rewire_cost
	if not bag.exchange(changes):
		return false
	stage = edge.to
	history.append(id)
	for flag in edge.set_flags:
		flags[flag] = true
	for faction in edge.reward.reputation:
		reputation[faction] = reputation.get(faction,0)+int(edge.reward.reputation[faction])
	return true
