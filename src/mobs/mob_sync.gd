class_name MobSync
extends Node
## Qui simule quel monstre. Chaque monstre éveillé est confié au joueur le plus proche : lui seul a la roche, le sol et le chemin
## autour de la bête, et ses combats n'ont aucun délai. Les autres affichent. En solo, tout nous revient.
## La répartition est décidée par un seul joueur du lieu (Net.is_master) et annoncée aux autres.

const RATE := 1.0 / 15.0
## On ne change pas de gardien pour quelques centimètres.
const KEEP := 4.0
const FIELDS := 11

var world: CaveWorld
var player: Player
var mobs := {}
## numéro du monstre -> id réseau du gardien. Absent = endormi.
var guard := {}
var _cd := 0.0
var _send := 0.0


func _ready() -> void:
	Net.told.connect(_told)
	Net.roster_changed.connect(_on_roster)


func add(m: Mob, n: int) -> void:
	m.net_id = n
	m.sync = self
	mobs[n] = m


func _process(delta: float) -> void:
	_cd -= delta
	if _cd <= 0.0:
		_cd = 0.25
		if Net.is_master():
			_share_out()
		_strays()
	_send += delta
	if _send >= RATE:
		_send = fmod(_send, RATE)
		_stream()


## Monstres sans numéro (tests) : simulés ici, comme en solo.
func _strays() -> void:
	for m: Mob in get_tree().get_nodes_in_group("monstre"):
		if m.net_id < 0:
			_near(m, m.global_position.distance_to(player.global_position) < Mob.WAKE)


func _near(m: Mob, near: bool) -> void:
	near = near and world.is_loaded(m.global_position)
	if near == m.is_physics_processing():
		return
	if near:
		m.wake()
	elif m.state == Mob.State.IDLE or m.global_position.distance_to(player.global_position) > Mob.WAKE * 1.4:
		m.sleep()


func _share_out() -> void:
	var where := {Net.me(): player.global_position}
	for a: Avatar in get_tree().get_nodes_in_group("avatar"):
		if Net.here().has(a.id):
			where[a.id] = a.global_position
	var moved := {}
	for n: int in mobs.keys():
		if not is_instance_valid(mobs[n]) or mobs[n].state == Mob.State.DEAD:
			mobs.erase(n)
			guard.erase(n)
			continue
		var m: Mob = mobs[n]
		var best := 0
		var best_d := Mob.WAKE
		for id: int in where:
			var d: float = where[id].distance_to(m.global_position)
			if d < best_d:
				best = id
				best_d = d
		var cur: int = guard.get(n, 0)
		if where.has(cur):
			var d: float = where[cur].distance_to(m.global_position)
			if (best and d < best_d + KEEP) or (best == 0 and d < Mob.WAKE * 1.4 and m.state != Mob.State.IDLE):
				best = cur
		if best != cur:
			moved[n] = best
	if moved:
		_assign(moved)
		Net.tell("gardiens", [moved])
	# Chunk pas encore chargé au moment de la répartition : on réessaie.
	for n: int in guard:
		if guard[n] == Net.me() and mobs.has(n) and not mobs[n].is_physics_processing():
			_near(mobs[n], true)


func _assign(d: Dictionary) -> void:
	for n: int in d:
		if d[n]:
			guard[n] = d[n]
		else:
			guard.erase(n)
		var m: Variant = mobs.get(n)
		if not is_instance_valid(m) or m.state == Mob.State.DEAD:
			continue
		if d[n] == 0:
			m.sleep()
		elif d[n] == Net.me():
			m.take_over()
			_near(m, true)
		else:
			m.follow()


## Un joueur arrive ou repart. Le meneur donne l'état complet aux nouveaux.
func _on_roster() -> void:
	var here := Net.here()
	for n: int in guard.keys():
		if guard[n] != Net.me() and not guard[n] in here:
			guard.erase(n)
			if is_instance_valid(mobs.get(n)) and mobs[n].state != Mob.State.DEAD:
				mobs[n].sleep()
	if Net.is_master() and here:
		var pos := {}
		for n: int in mobs:
			if is_instance_valid(mobs[n]):
				pos[n] = [mobs[n].global_position, mobs[n].hp]
		Net.tell("gardiens", [guard, pos])


func _stream() -> void:
	if not Net.active() or Net.here().is_empty():
		return
	var out := PackedFloat32Array()
	for n: int in guard:
		if guard[n] != Net.me() or not is_instance_valid(mobs.get(n)):
			continue
		var m: Mob = mobs[n]
		if not m.is_physics_processing():
			continue
		var p := m.global_position
		out.append_array(PackedFloat32Array([n, p.x, p.y, p.z, m.velocity.x, m.velocity.y, m.velocity.z, m.yaw, m.state, m.t, m.hp]))
		# Sous la taille d'un paquet : au-delà, il serait découpé et perdu plus souvent.
		if out.size() >= FIELDS * 24:
			Net.stream("monstres", [out])
			out = PackedFloat32Array()
	if out.size():
		Net.stream("monstres", [out])


func _told(kind: String, from: int, a: Array) -> void:
	match kind:
		"gardiens":
			if a.size() > 1:
				for n: int in a[1]:
					if is_instance_valid(mobs.get(n)) and guard.get(n, 0) != Net.me():
						mobs[n].global_position = a[1][n][0]
						mobs[n].hp = a[1][n][1]
			_assign(a[0])
		"monstres":
			var d: PackedFloat32Array = a[0]
			for i in range(0, d.size() - FIELDS + 1, FIELDS):
				var m: Variant = mobs.get(int(d[i]))
				if guard.get(int(d[i]), 0) == from and is_instance_valid(m):
					m.receive(Vector3(d[i + 1], d[i + 2], d[i + 3]), Vector3(d[i + 4], d[i + 5], d[i + 6]), d[i + 7], int(d[i + 8]), d[i + 9], d[i + 10])
		"frappe", "sonne":
			var m: Variant = mobs.get(a[0])
			if not is_instance_valid(m):
				return
			# Le gardien a changé pendant le trajet du message : on fait suivre.
			if not m.mine:
				if guard.get(a[0], 0) in Net.here() and guard[a[0]] != from:
					Net.tell_to(guard[a[0]], kind, a)
			elif kind == "frappe":
				m.hurt(a[1], a[2], a[3], a[4])
			else:
				m.stagger(a[1])


## Coup porté sur un monstre gardé par un autre.
func forward(m: Mob, kind: String, a: Array) -> void:
	Net.tell_to(guard.get(m.net_id, 0), kind, [m.net_id] + a)
