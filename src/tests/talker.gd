extends RefCounted

# Holds a conversation the way a player does: read to the end of a line, then pick an answer by its words.
static func options(game) -> Array:
	return Array(game.modal.split("\n")).filter(func(line): return line.length()>5 and line[0].is_valid_int() and line.substr(1,4)=="    ")


# Read on until there is something to answer or nothing left.
static func listen(game) -> void:
	for i in 24:
		if not game.conversation.active or options(game):
			return
		game.ticket.choose(1)


static func says(game, words: String) -> bool:
	listen(game)
	var list := options(game)
	for i in list.size():
		if words in list[i]:
			game.ticket.choose(i+1)
			return true
	return false


# A whole talk with one person: walk up in spirit, say these things in order, leave.
static func with(game, id: String, lines: Array) -> bool:
	var body: Node3D = game.people.find(id)
	if not body or not game.reach.talk(body):
		return false
	var ok := true
	for words in lines:
		if not says(game,words):
			ok = false
			print("  could not say \"%s\" to %s. Options: %s   Text: %s" % [words,id,options(game),game.modal.left(120)])
			break
	listen(game)
	game.ticket.close()
	return ok
