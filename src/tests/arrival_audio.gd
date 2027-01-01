extends SceneTree

# Component witness for the actual Arrival.step event and SoundBank routing.
# Stand-in actors provide the due rows; no campaign/recorded audio is changed.
class ScoreFixture extends RefCounted:
	var bank: SoundBank

class GameFixture extends Node3D:
	var player: Node3D
	var score := ScoreFixture.new()
	var targets := []
	var notices := []
	func notify(message: String) -> void:
		notices.append(message)

class RaidFixture extends Node3D:
	var game: GameFixture
	var routes := {"east":PackedVector3Array([Vector3(40,0,0)]),"west":PackedVector3Array([Vector3(-40,0,0)])}
	var lanes := {"east":{"name":"East"},"west":{"name":"West"}}
	var attackers := []

const IDS := ["ghoul.screech","mutant.roar","vehicle.horn"]
var passed := 0
var failed := 0
var game: GameFixture
var host: RaidFixture
var arrival: Arrival
var bank: SoundBank
var clips := {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("ARRIVAL_AUDIO_", "PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func prepare(rows: Array, muted := false) -> void:
	for actor in host.attackers:
		actor.free()
	host.attackers.clear()
	game.targets.clear()
	game.notices.clear()
	bank.counts.clear()
	bank.began.clear()
	for voice in bank.placed:
		voice.stop()
		voice.stream = null
	bank.mute = muted
	arrival.clear()
	arrival.tick = 14
	for row in rows:
		var actor := CharacterBody3D.new()
		game.add_child(actor)
		actor.set_meta("enemy",row[0])
		actor.set_meta("lane",row[1])
		actor.set_meta("wait",100)
		host.attackers.append(actor)
		game.targets.append(actor)


func cue(id: String) -> bool:
	var count: int = int(bank.counts.get(id,0))
	return count==1 and bank.counts.size()==1 and bank.placed.any(func(v): return v.playing and v.stream==clips[id] and v.get_meta("id","")==id)


func run() -> void:
	game = GameFixture.new()
	root.add_child(game)
	game.player = Node3D.new()
	game.add_child(game.player)
	host = RaidFixture.new()
	host.game = game
	game.add_child(host)
	var registered := {}
	for id in IDS:
		var path: String = "res://test-arrival-"+id+".wav"
		registered[id] = {"files":[path],"gain":0,"bus":"SFX","reach":160}
		clips[id] = AudioStreamWAV.new()
		clips[id].mix_rate = 8000
		clips[id].format = AudioStreamWAV.FORMAT_16_BITS
		var data := PackedByteArray()
		data.resize(32000)
		clips[id].data = data
	bank = SoundBank.new({"sounds":registered})
	game.add_child(bank)
	game.score.bank = bank
	for id in IDS:
		bank.streams[registered[id].files[0]] = clips[id]
	arrival = Arrival.new(host)

	prepare([["ghoul","east"],["ghoul","east"],["ghoul","west"]])
	arrival.step()
	check(cue("ghoul.screech"),"three ordinary due ghouls select only the existing ghoul cue")
	check(game.notices==["Dust   ·   East + West"] and arrival.alarm==600 and bank.placed.any(func(v): return v.playing and v.global_position.is_equal_approx(Vector3(20,2,0))),"existing two-lane notice, placement and cooldown stay unchanged")
	arrival.tick = 29
	arrival.step()
	check(bank.counts.get("ghoul.screech",0)==1 and game.notices.size()==1 and arrival.alarm==585,"repeat inside the same warning cooldown remains silent")

	prepare([["ghoul","east"],["ghoul_hardened","east"]])
	arrival.step()
	check(cue("ghoul.screech"),"hardened and ordinary ghouls share their existing cue")

	prepare([["heavy","east"],["ghoul","east"]])
	arrival.step()
	check(cue("mutant.roar"),"same-lane mixed arrivals do not masquerade as ghoul-only")

	prepare([["ghoul","east"],["heavy","west"]])
	arrival.step()
	check(cue("mutant.roar"),"mixed lanes retain the former non-boss cue")

	prepare([["ghoul","east"],["tyrant","west"]])
	arrival.step()
	check(cue("vehicle.horn"),"existing leader horn still takes priority")

	prepare([["ghoul","east"]],true)
	arrival.step()
	check(bank.counts.get("ghoul.screech",0)==1 and bank.counts.size()==1 and bank.placed.all(func(v): return not v.playing),"muted bank counts the intended cue without playback")

	prepare([["ghoul","east"]])
	bank.streams[registered["ghoul.screech"].files[0]] = null
	arrival.step()
	check(bank.counts.get("ghoul.screech",0)==1 and bank.counts.size()==1 and bank.placed.all(func(v): return not v.playing),"absent ghoul take stays silent instead of substituting a mutant")

	arrival = null
	game.free()
	await process_frame
	print("ARRIVAL_AUDIO_RESULT passed=%d failed=%d" % [passed,failed])
	quit(int(failed>0))
