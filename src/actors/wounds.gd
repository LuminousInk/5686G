class_name Wounds
extends RefCounted

# What a hit does to somebody besides the arithmetic: the flinch, the voice, and whether he drops what he was doing.
# Ticks before a tough one can be shaken again.
const STEADY := 110


static func take(brain, remaining: int) -> void:
	var actor: CharacterBody3D = brain.actor
	var full := int(brain.spec.max_hp)
	var share := maxi(0,int(actor.get_meta("had",full))-remaining)/float(full)
	actor.set_meta("had",remaining)
	var head: bool = actor.get_meta("head_hit",false)
	actor.set_meta("head_hit",false)
	# Something behind a plate feels the knock and no more.
	var plated: bool = actor.get_meta("struck_as","")=="metal"
	var rag: ActiveRagdoll = actor.get_meta("rag") if actor.has_meta("rag") else null
	HitReact.play(actor,brain.game,remaining,rag!=null or brain.bulk>0,.12 if plated else 1.0 if head else clampf(.45+share*2,0,.95))
	if brain.game.score:
		brain.game.score.cry(actor,"die" if remaining<=0 else "pain")
	if remaining<=0:
		brain.enter("dead")
		return
	if brain.squad:
		brain.squad.rouse(brain.game.player.position)
	brain.ploy.struck(remaining)
	# A body in the air or mid-charge keeps its course.
	if brain.legs.airborne():
		return
	var kind: String = brain.spec.archetype
	if kind in ["ghoul","deathclaw"] or (kind=="beast" and not brain.bulk):
		if brain.clock<int(actor.get_meta("shaken",-1)):
			return
		if brain.form.has("nerve"):
			actor.set_meta("shaken",brain.clock+int(brain.form.nerve))
		brain.reel(11)
		if rag:
			rag.stagger(&"UpperChest",actor.basis.z*9)
	elif kind=="beast" or brain.form.get("heavy",false):
		# Small hits only make it flinch. Each lost quarter of its health makes it reel, sooner if they went to the head.
		if head and not plated:
			brain.brink += full/12
		if remaining<=brain.brink:
			while brain.brink>=remaining:
				brain.brink -= maxi(1,full/4)
			brain.reel(40)
	elif kind in ["raider","bot"] and (head or share>.3) and brain.clock>int(actor.get_meta("shaken",0)):
		# A head shot, or a third of all he has, costs him what he was doing. Not twice running.
		actor.set_meta("shaken",brain.clock+STEADY)
		brain.reel(16)
		if rag:
			rag.stagger(&"UpperChest",actor.basis.z*9)
	elif rag:
		# Tougher bodies keep fighting but still take the blow.
		rag.stagger(&"UpperChest",actor.basis.z*5)
