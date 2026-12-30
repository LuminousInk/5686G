extends RefCounted

# Reserve ammo in one inventory exchange. The latch, ammo display, pose, and trigger
# then follow the same simulation clock, even with several physics ticks per frame.
const LATCH := .66
const READY := .78
var length := 0
var elapsed := 0
var seconds := 0.
var seated := false


func begin(game, transfer: int) -> int:
	var view = game.armory.view
	view.begin_reload(transfer)
	seconds = view.reload_left
	var rate := Engine.physics_ticks_per_second
	var bonus := roundi(float(game.progress.bonus("reload"))*rate/60.)
	var ready := maxi(1,ceili(seconds*READY*rate)-bonus)
	length = maxi(ready+1,roundi(ready/READY))
	elapsed = 0
	seated = false
	if view is Viewmodel and view.rigged:
		view.rigged.clips.speed_scale = seconds*rate/float(length)
	return ready


func advance(game) -> void:
	if elapsed >= length:
		return
	var view = game.armory.view
	if view.reload_left<=0. or view.loading<=0:
		# Swapping, restoring and firing cancel the pose, never a second inventory transfer.
		elapsed = length
		return
	elapsed += 1
	var phase := float(elapsed)/length
	view.reload_left = seconds*(1.-phase)
	if not seated and phase>=LATCH:
		seated = true
		if game.score:
			game.score.bank.play("gun.seat")
	if elapsed==length and view is Viewmodel and view.rigged:
		view.rigged.clips.speed_scale = 1.
