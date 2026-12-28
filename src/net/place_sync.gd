class_name PlaceSync
extends Node3D
## Branché par Main sur chaque scène de jeu : montre les autres joueurs du lieu et le butin au sol, envoie nos mouvements et nos gestes.

const RATE := 1.0 / 20.0

var place := ""
var player: Player
var avatars := {}
var _loot := {}
var _send := 0.0


static func attach(scene: Node3D, where: String, p: Player) -> PlaceSync:
	var s := PlaceSync.new()
	s.name = "PlaceSync"
	s.place = where
	s.player = p
	scene.add_child(s)
	return s


func _ready() -> void:
	Net.told.connect(_told)
	Net.roster_changed.connect(_roster)
	Events.gesture.connect(_gesture)
	Shared.changed.connect(_on_shared)
	var here: Dictionary = Shared.at(PlaceState.KEY, [place, "butin"], {})
	for n: String in here:
		_show(n, here[n], false)
	_roster()


func _on_shared(k: String, path: Array) -> void:
	if k != PlaceState.KEY or path.size() != 3 or path[0] != place or path[1] != "butin":
		return
	var it: Variant = Shared.at(k, path)
	if it != null:
		_show(path[2], it, true)
	elif _loot.has(path[2]):
		if is_instance_valid(_loot[path[2]]):
			_loot[path[2]].queue_free()
		_loot.erase(path[2])


func _show(n: String, it: Dictionary, moving: bool) -> void:
	_loot[n] = Pickup.show_loot(self, place, n, it, moving)


func _roster() -> void:
	var here := Net.here()
	for id: int in here:
		if not avatars.has(id):
			var a := Avatar.new()
			a.id = id
			avatars[id] = a
			add_child(a)
	for id: int in avatars.keys():
		if not id in here:
			avatars[id].queue_free()
			avatars.erase(id)


func _gesture(id: String, args: Array) -> void:
	Net.tell(id, args)


func _told(kind: String, from: int, a: Array) -> void:
	var av: Avatar = avatars.get(from)
	match kind:
		"gobelin":
			if av:
				av.receive(a)
		"geste", "mange":
			if av:
				av.gesture(kind, a)
		"petard":
			var b := Bomb.new()
			b.mine = false
			b.add_to_group("petard_%d" % from)
			add_child(b)
			b.throw(a[0], a[1], player.cave)
		"boum":
			for b: Bomb in get_tree().get_nodes_in_group("petard_%d" % from):
				b.boom(a[0])
				break


func _process(delta: float) -> void:
	_send += delta
	if _send < RATE:
		return
	_send = fmod(_send, RATE)
	if Net.active() and not Net.here().is_empty():
		Net.stream("gobelin", player.net_state())
