class_name CaveLayout
extends RefCounted
## Plan d'une strate : salles et tunnels décrits comme des volumes (SDF).
## Déterministe pour une graine donnée. Lecture seule après construction => utilisable depuis les threads.
## Convention : densité < 0 = air, > 0 = roche. Unités : mètres.

const VOX := 0.5
const N := 16
const CHUNK := VOX * N
const PAD := 2
## Échantillons par axe dans un bloc : -PAD .. N+PAD-1+1
const S := N + PAD * 2

enum { ROOM, TUNNEL }

class Prim:
	var type: int
	var a: Vector3
	var b: Vector3
	var r: Vector3
	var floor_y: float
	var box: AABB

var stratum: int
var rng := RandomNumberGenerator.new()
var seed_value: int
var rooms: Array[Dictionary] = []
var prims: Array[Prim] = []
## chunk -> indices des volumes qui le touchent. Un chunk absent est de la roche pleine, donc jamais généré.
var by_chunk := {}
var start := Vector3.ZERO
var exit := Vector3.ZERO
var camp := Vector3.ZERO
var ores: Array[Dictionary] = []
## Gisements de matériaux : {id, pos, normal, r, gem?}. `r` = rayon à laisser libre pour le reste du décor.
var nodes: Array[Dictionary] = []
var mobs: Array[Dictionary] = []
var shafts: Array[Vector3] = []
var _noise: FastNoiseLite


func _init(index: int, seed_in: int) -> void:
	stratum = index
	seed_value = seed_in
	rng.seed = hash(Vector2i(seed_in, index))
	_noise = make_noise()
	_build()


## Une instance par tâche : `offset` est modifié pendant l'échantillonnage, donc non partageable.
func make_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value & 0x7fffffff
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.11 * VOX
	n.fractal_octaves = 3
	n.fractal_gain = 0.45
	return n


func _build() -> void:
	var data: Dictionary = Db.STRATA[stratum]
	var total: int = data.rooms
	var chain := int(ceilf(total * 0.65))
	var heading := rng.randf() * TAU
	_room(Vector3.ZERO, Vector3(5.0, 3.6, 5.0), "start", -1)
	for i in range(1, total):
		var on_chain := i < chain
		var from := i - 1 if on_chain else rng.randi_range(1, chain - 2)
		var kind := "salle"
		if i == chain - 1:
			kind = "exit"
		elif i == chain / 2:
			kind = "camp"
		elif not on_chain:
			kind = "filon"
		var placed := false
		for attempt in 40:
			var spread := 0.9 + attempt * 0.08 if on_chain else PI
			var ang := heading + rng.randf_range(-spread, spread)
			var dist := rng.randf_range(13.0, 17.0) + attempt * 0.25
			var drop := rng.randf_range(1.2, 3.6) if on_chain else rng.randf_range(-2.0, 2.5)
			var c: Vector3 = rooms[from].floor + Vector3(cos(ang) * dist, -drop, sin(ang) * dist)
			if _free(c, from):
				var big := rng.randf_range(4.2, 7.2) if kind == "salle" else rng.randf_range(4.0, 5.2)
				_room(c, Vector3(big * rng.randf_range(0.8, 1.2), rng.randf_range(3.2, 5.4), big * rng.randf_range(0.8, 1.2)), kind, from)
				if on_chain:
					heading = ang
				placed = true
				break
		if not placed and on_chain:
			# Impasse : on repart en dessous, toujours reliable.
			var c2: Vector3 = rooms[from].floor + Vector3(cos(heading) * 16.0, -6.5, sin(heading) * 16.0)
			_room(c2, Vector3(5, 4, 5), kind, from)
	# Une boucle : deux salles proches non voisines sont reliées, pour éviter les allers-retours.
	for i in range(2, rooms.size()):
		for j in range(0, i - 2):
			var d: Vector3 = rooms[i].floor - rooms[j].floor
			if d.length() < 19.0 and absf(d.y) < 5.0 and rng.randf() < 0.35:
				_tunnel(rooms[i].floor, rooms[j].floor, 1.35)
	_index()
	start = rooms[0].floor
	for r in rooms:
		if r.kind == "exit":
			exit = r.floor
		elif r.kind == "camp":
			camp = r.floor
	_populate(data)


func _free(c: Vector3, from: int) -> bool:
	for i in rooms.size():
		if i == from:
			continue
		var d: Vector3 = rooms[i].floor - c
		if Vector2(d.x, d.z).length() < 13.0 and absf(d.y) < 9.0:
			return false
	return true


func _room(fl: Vector3, r: Vector3, kind: String, from: int) -> void:
	var p := Prim.new()
	p.type = ROOM
	p.floor_y = fl.y
	p.a = fl + Vector3(0, r.y * 0.35, 0)
	p.r = r
	p.box = AABB(p.a - r, r * 2.0).grow(1.6)
	prims.append(p)
	rooms.append({"floor": fl, "r": r, "kind": kind, "id": rooms.size(), "from": from})
	if from >= 0:
		_tunnel(rooms[from].floor, fl, rng.randf_range(1.45, 2.0))


func _tunnel(a: Vector3, b: Vector3, r: float) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * rng.randf_range(-2.6, 2.6)
	var mid := (a + b) * 0.5 + side
	for seg: Array in [[a, mid], [mid, b]]:
		var p := Prim.new()
		p.type = TUNNEL
		p.a = seg[0] + Vector3(0, r * 0.62, 0)
		p.b = seg[1] + Vector3(0, r * 0.62, 0)
		p.r = Vector3(r, r, r)
		p.box = AABB(p.a, Vector3.ZERO).expand(p.b).grow(r + 1.4)
		prims.append(p)


func _index() -> void:
	for i in prims.size():
		_index_box(prims[i].box, i)


func _index_box(box: AABB, i: int) -> void:
	var lo := chunk_of(box.position)
	var hi := chunk_of(box.end)
	for z in range(lo.z, hi.z + 1):
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var k := Vector3i(x, y, z)
				if not by_chunk.has(k):
					by_chunk[k] = PackedInt32Array()
				by_chunk[k].append(i)


static func chunk_of(p: Vector3) -> Vector3i:
	return Vector3i((p / CHUNK).floor())


## Densité d'un chunk, marge comprise. `digs` = sphères creusées par le joueur (xyz, rayon).
func density_block(c: Vector3i, noise: FastNoiseLite, digs: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(S * S * S)
	out.fill(1.5)
	var base := c * N - Vector3i(PAD, PAD, PAD)
	noise.offset = Vector3(base)
	# Échantillonnage natif d'un bloc entier : ~40x plus rapide qu'un appel GDScript par voxel.
	var images := noise.get_image_3d(S, S, S, false, false)
	var nz: Array[PackedByteArray] = []
	for im in images:
		nz.append(im.get_data())
	var org := Vector3(base) * VOX
	for pi: int in by_chunk.get(c, PackedInt32Array()):
		var p := prims[pi]
		var lo := Vector3i(((p.box.position - org) / VOX).ceil()).clampi(0, S)
		var hi := Vector3i(((p.box.end - org) / VOX).floor()).clampi(-1, S - 1)
		if p.type == ROOM:
			var ir := Vector3.ONE / p.r
			var rm := minf(p.r.x, minf(p.r.y, p.r.z))
			for z in range(lo.z, hi.z + 1):
				var layer := nz[z]
				var qz := (org.z + z * VOX - p.a.z) * ir.z
				for y in range(lo.y, hi.y + 1):
					var wy := org.y + y * VOX
					var qy := (wy - p.a.y) * ir.y
					var fl := p.floor_y - wy
					var qyz := qz * qz + qy * qy
					var i := lo.x + y * S + z * S * S
					var row := y * S
					for x in range(lo.x, hi.x + 1):
						var qx := (org.x + x * VOX - p.a.x) * ir.x
						var n := (layer[x + row] - 127.5) * 0.0157
						var d := maxf((sqrt(qx * qx + qyz) - 1.0) * rm + n * 1.15, fl + n * 0.28)
						if d < out[i]:
							out[i] = d
						i += 1
		else:
			var ab := p.b - p.a
			var inv := 1.0 / maxf(ab.length_squared(), 0.001)
			var r := p.r.x
			# Le bruit ne pince jamais un tunnel sous 1 m de rayon : tout reste atteignable.
			var cap := r - 1.0
			for z in range(lo.z, hi.z + 1):
				var layer := nz[z]
				for y in range(lo.y, hi.y + 1):
					var w := Vector3(org.x + lo.x * VOX, org.y + y * VOX, org.z + z * VOX) - p.a
					var i := lo.x + y * S + z * S * S
					var row := y * S
					for x in range(lo.x, hi.x + 1):
						var t := clampf(w.dot(ab) * inv, 0.0, 1.0)
						var q := w - ab * t
						var n := (layer[x + row] - 127.5) * 0.0157
						var d := maxf(q.length() - r + minf(n * 0.75, cap), -q.y - r * 0.62 + n * 0.22)
						if d < out[i]:
							out[i] = d
						i += 1
						w.x += VOX
	for dig: Vector4 in digs:
		var ctr := Vector3(dig.x, dig.y, dig.z)
		var reach := Vector3.ONE * (dig.w + 1.0)
		var lo := Vector3i(((ctr - reach - org) / VOX).ceil()).clampi(0, S)
		var hi := Vector3i(((ctr + reach - org) / VOX).floor()).clampi(-1, S - 1)
		for z in range(lo.z, hi.z + 1):
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var d := (org + Vector3(x, y, z) * VOX).distance_to(ctr) - dig.w
					var i := x + y * S + z * S * S
					if d < out[i]:
						out[i] = d
	return out


## Densité en un point (placement d'objets). Même formule que density_block.
func sample(w: Vector3) -> float:
	var n := _noise.get_noise_3dv(w / VOX) * 2.0
	var best := 1.5
	for pi: int in by_chunk.get(chunk_of(w), PackedInt32Array()):
		var p := prims[pi]
		var d: float
		if p.type == ROOM:
			d = maxf((((w - p.a) / p.r).length() - 1.0) * minf(p.r.x, minf(p.r.y, p.r.z)) + n * 1.15, p.floor_y - w.y + n * 0.28)
		else:
			var ab := p.b - p.a
			var t := clampf((w - p.a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			var q := w - p.a - ab * t
			d = maxf(q.length() - p.r.x + minf(n * 0.75, p.r.x - 1.0), -q.y - p.r.x * 0.62 + n * 0.22)
		best = minf(best, d)
	return best


func gradient(p: Vector3) -> Vector3:
	var e := 0.3
	return Vector3(
		sample(p + Vector3(e, 0, 0)) - sample(p - Vector3(e, 0, 0)),
		sample(p + Vector3(0, e, 0)) - sample(p - Vector3(0, e, 0)),
		sample(p + Vector3(0, 0, e)) - sample(p - Vector3(0, 0, e))).normalized()


## Avance depuis l'air jusqu'à la paroi. Renvoie {} si rien trouvé.
func march(from: Vector3, dir: Vector3, limit := 16.0) -> Dictionary:
	var t := 0.0
	while t < limit:
		var p := from + dir * t
		var d := sample(p)
		if d > -0.02:
			return {"pos": p, "normal": -gradient(p)}
		t += maxf(0.12, -d * 0.6)
	return {}


func ground(p: Vector3) -> Vector3:
	var hit := march(p + Vector3.UP * 1.2, Vector3.DOWN, 8.0)
	return hit.pos if hit else p


func _pick(weights: Dictionary) -> String:
	var sum := 0.0
	for k: String in weights:
		sum += weights[k]
	var r := rng.randf() * sum
	for k: String in weights:
		r -= weights[k]
		if r <= 0.0:
			return k
	return weights.keys()[0]


func _populate(data: Dictionary) -> void:
	for room in rooms:
		if room.kind == "start":
			shafts.append(room.floor)
			_ore_in(room, "bronze" if stratum == 0 else _pick(data.ores))
			continue
		if room.kind == "camp":
			continue
		var n := rng.randi_range(2, 3) + (3 if room.kind == "filon" else 0)
		for i in n:
			_ore_in(room, _pick(data.ores))
		if rng.randf() < 0.3 and room.r.y > 3.8:
			shafts.append(room.floor)
	var hosts := rooms.filter(func(r: Dictionary) -> bool: return r.kind not in ["start", "camp"])
	for i in int(data.count):
		var room: Dictionary = hosts[i % hosts.size()]
		var ang := rng.randf() * TAU
		var p: Vector3 = room.floor + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.5, minf(room.r.x, room.r.z) * 0.6)
		mobs.append({"id": _pick(data.mobs), "pos": ground(p) + Vector3.UP * 0.1})
	_gather()


## Gisements de matériaux, d'après Db.GISEMENTS. Tirage à part : le reste de la strate ne bouge pas quand la table change.
func _gather() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([seed_value, stratum, "gisements"])
	var where := rooms.filter(func(r: Dictionary) -> bool: return r.kind != "camp")
	var turn := 0
	for id: String in Db.GISEMENTS:
		var d: Dictionary = Db.GISEMENTS[id]
		for i in int(d.strates[stratum]):
			# De salle en salle : jamais tout le bois au même endroit.
			turn += 1
			for attempt in 24:
				var n := _node_spot(dice, where[(turn + attempt / 8) % where.size()], d)
				if n.is_empty():
					continue
				n.id = id
				n.r = d.r
				if d.has("gems"):
					n.gem = _roll(dice, d.gems[stratum])
				nodes.append(n)
				break


static func _roll(dice: RandomNumberGenerator, weights: Dictionary) -> String:
	var sum := 0.0
	for k: String in weights:
		sum += weights[k]
	var x := dice.randf() * sum
	for k: String in weights:
		x -= weights[k]
		if x <= 0.0:
			return k
	return weights.keys()[0]


## Un endroit crédible : au pied des parois, sur la paroi à portée de pioche, ou au plafond quand il est bas.
func _node_spot(dice: RandomNumberGenerator, room: Dictionary, d: Dictionary) -> Dictionary:
	var a := dice.randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	var hit: Dictionary
	match d.on:
		"mur": hit = march(room.floor + Vector3.UP * dice.randf_range(0.7, 1.5), dir)
		"sol": hit = march(room.floor + Vector3.UP * 0.7, dir)
		_: hit = march(room.floor + dir * dice.randf_range(1.0, maxf(1.2, minf(room.r.x, room.r.z) * 0.85)) + Vector3.UP * 0.6, Vector3.UP, 4.0)
	if hit.is_empty():
		return {}
	var p: Vector3 = hit.pos
	var n: Vector3 = hit.normal
	match d.on:
		"sol":
			p = ground(p - dir * (d.r + dice.randf_range(0.0, 0.7)))
			n = Vector3.UP
			if absf(p.y - room.floor.y) > 0.9:
				return {}
		"mur":
			if absf(n.y) > 0.6 or p.y > room.floor.y + 2.0:
				return {}
		_:
			if n.y > -0.5 or p.y - ground(p + Vector3.DOWN * 0.4).y > 3.1:
				return {}
	if p.distance_to(room.floor) > maxf(room.r.x, room.r.z) * 1.35 or p.distance_to(start) < 2.6 or p.distance_to(exit) < 2.4 or p.distance_to(camp) < 2.8:
		return {}
	for o in ores:
		if o.pos.distance_to(p) < d.r + 0.9:
			return {}
	for o in nodes:
		if o.pos.distance_to(p) < d.r + o.r + 0.3:
			return {}
	if d.on != "plafond":
		# Les passages restent libres.
		for q in prims:
			if q.type == 1 and Geometry3D.get_closest_point_to_segment(p, q.a, q.b).distance_to(p) < 1.0 + d.r:
				return {}
	return {"pos": p, "normal": n}


func _ore_in(room: Dictionary, metal: String) -> void:
	for attempt in 14:
		var ang := rng.randf() * TAU
		var from: Vector3 = room.floor + Vector3.UP * rng.randf_range(0.6, 1.5)
		var hit := march(from, Vector3(cos(ang), rng.randf_range(-0.12, 0.1), sin(ang)).normalized())
		if hit.is_empty() or hit.pos.y > room.floor.y + 2.0:
			continue
		var ok := true
		for o in ores:
			if o.pos.distance_to(hit.pos) < 2.2:
				ok = false
		# Pas de filon au milieu d'un passage.
		if ok and hit.pos.distance_to(room.floor) < maxf(room.r.x, room.r.z) * 1.35:
			ores.append({"metal": metal, "pos": hit.pos, "normal": hit.normal})
			return
