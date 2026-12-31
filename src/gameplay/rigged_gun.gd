class_name RiggedGun
extends Node3D

# A held gun that came with its own hands and its own fire, reload and draw clips.
# sight: the point the eye looks through, in the model's space at rest. tip: where the shot leaves. back: how far the sight sits from the eye.
const FITS := {
	"rattler":{"sight":Vector3(.121,-.083,-.231),"tip":Vector3(.121,-.114,-.55),"scale":1.2,"turn":0.0,"back":.27,"reload":1.5},
	"sundog":{"yaw":-.077,"sight":Vector3(.158,-.107,-.416),"tip":Vector3(.16,-.17,-.9),"scale":1.05,"turn":0.0,"back":.3,"reload":1.6},
	"arcwell":{"sight":Vector3(.364,-.319,-.78),"tip":Vector3(.372,-.545,-1.68),"scale":.52,"turn":PI*.5,"back":.3,"reload":1.4},
	"zenith":{"sight":Vector3(.152,-.082,-.3),"tip":Vector3(.157,-.19,-.87),"scale":1.15,"turn":0.0,"back":.34,"reload":1.7}
}
const EYE := Vector3(0,.181,.335)
var clips: AnimationPlayer
var spec: Dictionary


static func compatible(id: String, model: Node3D) -> bool:
	# Incomplete authored hands must not sit on top of the static view's hands.
	if FITS.has(id) and not model.find_children("*","AnimationPlayer",true,false).is_empty():
		return fits(id,model)
	return model.find_child("MuzzlePoint",true,false) is Node3D


static func fits(id: String, model: Node3D) -> bool:
	if not model or not FITS.has(id):
		return false
	var players := model.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return false
	for action in ["raise","idle","fire","reload"]:
		if not players[0].has_animation(action):
			return false
	return true


func wear(id: String, model: Node3D) -> void:
	spec = FITS[id]
	name = "Rigged"
	# Some authors hold the gun a little off the line of sight. Square it up around the sight.
	basis = Basis(Vector3.UP,spec.get("yaw",0.0)).scaled(Vector3.ONE*spec.scale)
	position = EYE-Vector3(0,0,spec.back)-basis*spec.sight
	model.reparent(self,false)
	model.transform = Transform3D(Basis(Vector3.UP,PI+spec.turn),Vector3.ZERO)
	clips = model.find_children("*","AnimationPlayer",true,false)[0]
	clips.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	clips.animation_finished.connect(func(_done): clips.play("idle",.12))
	Visuals.pivot(self,"MuzzlePoint",spec.tip)
	clips.play("raise",0,1.6)


func act(clip: String) -> void:
	clips.stop(true)
	var pace: float = clips.get_animation("reload").length/spec.reload if clip=="reload" else 1.0
	clips.play(clip,.05,pace)
