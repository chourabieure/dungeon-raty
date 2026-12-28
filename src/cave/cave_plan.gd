class_name CavePlan
extends RefCounted
## Mise en scène d'une strate : voies ferrées, étais, coins de vie abandonnés, gros rochers. Complète le semis de CaveDecor.
## Déterministe : tout part de `layout` et de sa graine, donc identique chez tous les joueurs et à toutes les qualités graphiques.
##
## Règles de placement :
## - on s'adosse aux parois ; le couloir de passage (axe des tunnels) reste libre, comme le camp, la corde, le puits et les filons ;
## - un objet se pose sur le plan de ses quatre appuis, jamais dans la roche ni au-dessus du vide ;
## - deux objets ne se chevauchent pas.

## Encombrement au sol (rayon, m) des pièces posées. Absent = petit objet, 0.2.
const SIZE := {
	"wagonnet": 0.62, "caisse_eventree": 0.42, "tonneau_couche": 0.42, "sacs": 0.42, "planches": 0.5, "brouette": 0.6, "outils": 0.42, "table": 0.52, "tas_minerai": 0.46, "etai_casse": 0.75, "panneau": 0.2,
	"rocher": 0.62, "eboulis": 0.9, "stalagmite_geante": 0.45, "champi_geant": 0.55, "champi_b": 0.3, "cage": 0.45, "pile_cranes": 0.38, "stele": 0.34, "sarcophage": 0.8, "equipement": 0.42,
	"cristal_grand": 0.5, "geode": 0.5, "basalte": 0.55, "bouche": 0.72, "obsidienne": 0.36, "mare_braise": 0.58, "nid": 0.3, "corde_lovee": 0.28,
}
## Pièces qui arrêtent le joueur et les monstres.
const SOLID := ["wagonnet", "caisse_eventree", "tonneau_couche", "sacs", "brouette", "table", "tas_minerai", "rocher", "eboulis", "stalagmite_geante", "champi_geant", "pile_cranes", "stele", "sarcophage", "cristal_grand", "geode", "basalte", "etai_casse", "bouche", "etai"]

## Coins de vie : [pièce, le long du mur, distance au mur, angle en degrés, échelle]. Un sixième élément pose la pièce sur la précédente du nom donné.
const COINS := {
	"reserve": [["caisse_eventree", -0.75, 0.62, 12, 1.0], ["tonneau_couche", 0.25, 0.62, 78, 1.0], ["sacs", 1.25, 0.60, -10, 1.0], ["corde_lovee", -0.2, 1.35, 40, 1.0], ["seau", 0.95, 1.25, 0, 1.0]],
	"pause": [["table", 0.0, 0.75, 4, 1.0], ["vaisselle", -0.18, 0.0, 0, 1.0, "table"], ["bougies", 0.30, 0.02, 30, 0.8, "table"], ["tabouret", -0.35, 1.35, 20, 1.0], ["tabouret", 0.95, 0.75, 70, 1.0], ["sacs", -1.25, 0.6, 15, 0.95]],
	"chantier": [["tas_minerai", -0.7, 0.65, 0, 1.0], ["brouette", 0.55, 1.0, 150, 1.0], ["outils", -0.5, 1.6, 35, 1.0], ["seau", 1.4, 0.55, 0, 1.0], ["panneau", -1.6, 0.5, 8, 1.0]],
	"menuiserie": [["planches", 0.0, 0.6, 88, 1.0], ["outils", 0.35, 1.35, -30, 1.0], ["caisse_eventree", -1.3, 0.62, -12, 1.0], ["bougies", 1.05, 0.5, 0, 1.0]],
	"effondrement": [["etai_casse", 0.0, 0.8, 8, 1.0], ["eboulis", -1.5, 0.65, 0, 0.85], ["equipement", 0.6, 1.6, 60, 1.0]],
	"veillee": [["table", 0.0, 0.8, -6, 1.0], ["crane", 0.12, 0.0, 170, 0.8, "table"], ["bougies", -0.30, 0.0, 0, 0.8, "table"], ["tabouret", 0.3, 1.4, 0, 1.0], ["equipement", -1.2, 0.8, 80, 1.0], ["urne", 1.05, 0.5, 0, 0.9]],
	"ossements": [["cage", -0.6, 0.7, -35, 1.1], ["cage", 0.7, 1.0, 120, 0.9], ["os", 0.0, 1.5, 0, 1.3], ["crane", 0.15, 0.6, 200, 1.1], ["crane", -1.4, 0.55, 150, 1.0], ["urne", 1.6, 0.45, 30, 1.0]],
	"depot": [["sacs", -0.6, 0.6, 5, 1.1], ["sacs", 0.55, 0.55, 170, 0.95], ["planches", 1.7, 0.6, 85, 1.0], ["corde_lovee", 0.0, 1.35, 0, 1.0], ["bougies", -1.45, 0.45, 0, 1.0]],
	"terrier": [["nid", 0.0, 0.5, 0, 1.1], ["os", 0.55, 0.7, 40, 1.0], ["nid", -0.75, 0.62, 80, 0.85], ["crane", 0.3, 1.1, 20, 0.9], ["sacs", 1.35, 0.55, -20, 0.9]],
	"bosquet": [["champi_geant", 0.0, 0.85, 0, 1.0], ["champi_b", 0.85, 0.6, 20, 1.3], ["vesses", -0.75, 0.75, 0, 1.2], ["champi_b", -1.15, 0.45, 90, 0.9], ["fougere", 0.45, 1.45, 0, 1.2], ["champi_a", -0.35, 1.5, 0, 1.2]],
	"tombes": [["stele", -1.15, 0.45, 4, 1.0], ["stele", 0.0, 0.42, -5, 1.1], ["stele", 1.15, 0.45, 7, 0.95], ["bougies", -0.55, 0.85, 0, 1.0], ["urne", 0.6, 0.6, 0, 0.9], ["bougies", 0.25, 1.0, 50, 0.8]],
	"tombeau": [["sarcophage", 0.0, 0.75, 90, 1.0], ["urne", 1.2, 0.45, 0, 1.0], ["urne", -1.2, 0.5, 60, 0.8], ["bougies", 0.75, 1.35, 0, 1.0], ["pile_cranes", -1.9, 0.55, 10, 1.0]],
	"charnier": [["pile_cranes", 0.0, 0.5, 0, 1.0], ["cage", 0.95, 0.8, 50, 1.0], ["os", -0.7, 0.8, 20, 1.2], ["equipement", 0.2, 1.4, 15, 1.0], ["bougies", -0.5, 0.45, 0, 0.9]],
	"jardin": [["cristal_grand", 0.0, 0.6, 0, 1.0], ["geode", 1.2, 0.7, 5, 1.0], ["fleur_cristal", -0.75, 0.8, 0, 1.0], ["fleur_cristal", 0.6, 1.3, 60, 0.8], ["fleur_cristal", -1.1, 0.4, 20, 1.2]],
	"orgues": [["basalte", 0.0, 0.5, 0, 1.0], ["basalte", 0.95, 0.42, 30, 0.8], ["obsidienne", -0.9, 0.6, 0, 1.0], ["mare_braise", 0.2, 1.45, 10, 0.9]],
	"fumerolles": [["bouche", 0.0, 0.8, 0, 1.0], ["bouche", 1.15, 0.65, 40, 0.65], ["obsidienne", -0.85, 0.5, 20, 1.1], ["equipement", -0.3, 1.6, 70, 1.0]],
}
## Les coins de vie sont agrandis d'un bloc : le mobilier est à taille de mineur, pas de gobelin.
const COIN_SCALE := 1.25
## Pièces minces : relevées pour ne pas disparaître sous les bosses du sol.
const LIFT := {"outils": 0.05, "planches": 0.03, "equipement": 0.03, "corde_lovee": 0.02, "nid": 0.02, "mare_braise": 0.03}
## Par strate : coins possibles, gros éléments naturels au pied des parois, et si la mine y a posé ses rails.
const STRATES := [
	{"coins": ["reserve", "pause", "chantier", "menuiserie", "effondrement", "terrier", "depot"], "nature": ["rocher", "eboulis", "stalagmite_geante", "rocher"], "rails": true},
	{"coins": ["bosquet", "bosquet", "bosquet", "reserve", "pause", "chantier", "terrier", "depot"], "nature": ["champi_geant", "rocher", "vesses", "champi_geant"], "rails": true},
	{"coins": ["tombes", "tombeau", "charnier", "effondrement", "ossements", "veillee", "tombes", "depot"], "nature": ["stalagmite_geante", "pile_cranes", "cage", "rocher"], "rails": true},
	{"coins": ["jardin", "jardin", "jardin", "pause", "chantier", "ossements", "veillee"], "nature": ["cristal_grand", "geode", "rocher", "cristal_grand"], "rails": false},
	{"coins": ["orgues", "fumerolles", "orgues", "fumerolles", "effondrement", "charnier", "chantier"], "nature": ["basalte", "obsidienne", "eboulis", "bouche"], "rails": true},
]

## chunk -> [[pièce, Transform3D du monde]]
var by_chunk := {}
## Emprises déjà prises : centre + rayon. Le semis les évite aussi.
var taken: Array[Vector4] = []
## Coins posés : [nom, pied du mur, direction de la salle]. Sert aux captures et aux tests.
var anchors: Array[Array] = []
var _l: CaveLayout
var _rng := RandomNumberGenerator.new()
var _lanes: Array[PackedVector3Array] = []
## Dernière pièce posée par nom, pour ce qui se pose dessus.
var _last := {}

var _bag: Array = []

static var _plans := {}
static var _mutex := Mutex.new()


## Un plan par grotte, calculé une fois par le premier thread qui le demande, en lecture seule ensuite.
static func of(layout: CaveLayout) -> CavePlan:
	var id := layout.get_instance_id()
	_mutex.lock()
	if not _plans.has(id):
		if _plans.size() > 3:
			_plans.clear()
		var p := CavePlan.new()
		p._build(layout)
		_plans[id] = p
	var out: CavePlan = _plans[id]
	_mutex.unlock()
	return out


static func pieces(stratum: int) -> Array:
	var out := {"rail": 1, "rail_casse": 1, "wagonnet": 1, "etai": 1, "lanterne_susp": 1, "tas_minerai": 1}
	for c: String in STRATES[stratum].coins:
		for e: Array in COINS[c]:
			out[e[0]] = 1
	for n: String in STRATES[stratum].nature:
		out[n] = 1
	return out.keys()


func at(key: Vector3i) -> Array:
	return by_chunk.get(key, [])


## Une emprise recouvre-t-elle ce point ?
func covers(p: Vector3, margin := 0.0) -> bool:
	for t in taken:
		var r := t.w + margin
		if absf(p.y - t.y) < 1.6 and Vector2(p.x - t.x, p.z - t.z).length_squared() < r * r:
			return true
	return false


func _build(layout: CaveLayout) -> void:
	_l = layout
	_rng.seed = hash([layout.seed_value, layout.stratum, 7919])
	var def: Dictionary = STRATES[layout.stratum]
	for p in _l.prims:
		if p.type == CaveLayout.TUNNEL:
			var down := Vector3.UP * p.r.x * 0.62
			_lanes.append(PackedVector3Array([p.a - down, p.b - down]))
	_reserve(_l.start, 2.0)
	_reserve(_l.exit, 1.7)
	_reserve(_l.camp, 2.4)
	for o in _l.ores:
		_reserve(o.pos, 0.75)
	var nodes: Variant = _l.get("nodes")
	if nodes is Array:
		for o: Dictionary in nodes:
			_reserve(o.pos, float(o.r) + 0.2)
	for r in _l.rooms:
		if r.kind != "start" and r.kind != "camp":
			# Bouquet lumineux posé par CaveScene._glow_light.
			var a: float = r.id * 4.1
			var hit := _l.march(r.floor + Vector3.UP * 0.5, Vector3(cos(a), -0.05, sin(a)))
			if hit:
				_reserve(hit.pos + hit.normal * 0.6, 0.8)
	if def.rails:
		_rails()
	_props(def)
	for r in _l.rooms:
		_room(r, def)


func _reserve(p: Vector3, r: float) -> void:
	taken.append(Vector4(p.x, p.y, p.z, r))


func _put(id: String, t: Transform3D) -> void:
	var k := CaveLayout.chunk_of(t.origin)
	if not by_chunk.has(k):
		by_chunk[k] = []
	by_chunk[k].append([id, t])
	_last[id] = t


## Sol sous un point, au centimètre : CaveLayout.ground() avance par pas de 12 cm, trop grossier pour poser un objet.
func ground(p: Vector3) -> Vector3:
	var g := _l.ground(p)
	var hi := g + Vector3.UP * 0.16
	var lo := g + Vector3.DOWN * 0.10
	if _l.sample(hi) > 0.0 or _l.sample(lo) < 0.0:
		return g
	for i in 6:
		var m := (hi + lo) * 0.5
		if _l.sample(m) < 0.0:
			hi = m
		else:
			lo = m
	return lo


func lane_distance(p: Vector3) -> float:
	var best := INF
	for s in _lanes:
		var c := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
		if absf(c.y - p.y) < 2.0:
			best = minf(best, Vector2(c.x - p.x, c.z - p.z).length())
	return best


## Pose une pièce au sol. Refuse la roche, le vide, les chevauchements et les couloirs.
func pose(id: String, p: Vector3, yaw: float, k: float) -> bool:
	var r: float = SIZE.get(id, 0.2) * k
	if covers(p, r * 0.92) or lane_distance(p) < r + (0.75 if id in SOLID else 0.3):
		return false
	var c := ground(p)
	var pts: Array[Vector3] = []
	for i in 4:
		var a := yaw + PI * 0.25 + i * PI * 0.5
		var q := c + Vector3(sin(a), 0, cos(a)) * r * 0.8
		var g := ground(q)
		if absf(g.y - c.y) > 0.22 + r * 0.45 or _l.sample(Vector3(q.x, g.y + 0.3, q.z)) > -0.05:
			return false
		pts.append(g)
	if _l.sample(c + Vector3.UP * 0.55 * k) > -0.12:
		return false
	var n := (pts[2] - pts[0]).cross(pts[3] - pts[1]).normalized()
	n = n if n.y > 0.0 else -n
	if n.y < 0.85:
		return false
	var b := Basis(Vector3.UP, yaw)
	var side := n.cross(b.z).normalized()
	b = Basis(side, n, side.cross(n))
	var y := (pts[0].y + pts[1].y + pts[2].y + pts[3].y) * 0.25
	# Sur une bosse, les quatre appuis sont plus bas que le centre : la pièce finirait enterrée.
	if c.y - y > 0.10 + 0.05 * k:
		return false
	_put(id, Transform3D(b.scaled_local(Vector3.ONE * k), Vector3(c.x, minf(y, c.y) - 0.02 - 0.03 * k + LIFT.get(id, 0.0) * k * 1.6, c.z)))
	_reserve(c, r)
	return true


## Un pan de mur dégagé vu du centre d'une salle : {pos, out, yaw}, {} si rien de convenable.
func _wall(r: Dictionary, a: float) -> Dictionary:
	var hit := _l.march(r.floor + Vector3.UP * 0.7, Vector3(cos(a), 0, sin(a)), 12.0)
	if hit.is_empty() or absf(hit.normal.y) > 0.75 or hit.pos.distance_to(r.floor) < 2.4:
		return {}
	var out := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	var foot := ground(hit.pos + out * 0.6)
	if absf(foot.y - r.floor.y) > 1.1 or lane_distance(foot) < 1.3:
		return {}
	return {"pos": foot - out * 0.6, "out": out, "yaw": atan2(-out.x, -out.z)}


func _room(r: Dictionary, def: Dictionary) -> void:
	var size: float = minf(r.r.x, r.r.z)
	var want: int = {"start": 2, "camp": 2, "exit": 2, "filon": 2}.get(r.kind, 4 if size > 5.0 else 3)
	var used: Array[Vector3] = []
	var a0 := _rng.randf() * TAU
	for i in 24:
		if used.size() >= want:
			break
		var w := _wall(r, a0 + i * 2.399)
		if w.is_empty() or used.any(func(u: Vector3) -> bool: return u.distance_to(w.pos) < 3.2):
			continue
		# Sac sans remise : chaque coin de la strate sort une fois avant qu'un autre revienne.
		if _bag.is_empty():
			_bag = def.coins.duplicate()
			for j in range(_bag.size() - 1, 0, -1):
				var o := _rng.randi_range(0, j)
				var swap: String = _bag[j]
				_bag[j] = _bag[o]
				_bag[o] = swap
		# Près des filons isolés, on travaille.
		var coin: String = "chantier" if r.kind == "filon" and used.is_empty() and "chantier" in def.coins else _bag[-1]
		if _coin(coin, w) >= 2:
			if coin == _bag[-1]:
				_bag.pop_back()
			used.append(w.pos)
			anchors.append([coin, w.pos, w.out])
	# Roche et végétation massives : elles comblent les pans de mur restés nus.
	var a1 := _rng.randf() * TAU
	var n := 0
	for i in 24:
		if n >= 4 + int(size > 5.0) * 3:
			break
		var w := _wall(r, a1 + i * 2.399)
		if w.is_empty():
			continue
		var id: String = def.nature[_rng.randi() % def.nature.size()]
		var k := _rng.randf_range(0.85, 1.6)
		if pose(id, w.pos + w.out * (SIZE.get(id, 0.2) * k * 0.7 + 0.12), w.yaw + _rng.randf_range(-0.5, 0.5), k):
			n += 1


func _coin(name: String, w: Dictionary) -> int:
	var n := 0
	var side := Basis(Vector3.UP, w.yaw).x
	# En miroir une fois sur deux, et chaque pièce peut manquer ou pivoter : deux coins du même nom ne se ressemblent pas.
	var flip := -1.0 if _rng.randf() < 0.5 else 1.0
	_last.clear()
	var list: Array = COINS[name]
	for i in list.size():
		var e: Array = list[i]
		var absent := i > 0 and _rng.randf() < 0.12
		var turn := _rng.randf_range(-0.3, 0.3)
		var grow := _rng.randf_range(0.92, 1.1)
		var slip := Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.03, 0.12))
		if absent:
			continue
		if e.size() > 5:
			if _last.has(e[5]):
				var base: Transform3D = _last[e[5]]
				_put(e[0], base * Transform3D(Basis(Vector3.UP, deg_to_rad(e[3]) + turn).scaled(Vector3.ONE * e[4]), Vector3(e[1], 0.640, e[2])))
			continue
		if pose(e[0], w.pos + (side * (e[1] + slip.x) * flip + w.out * (e[2] + slip.y)) * COIN_SCALE, w.yaw + deg_to_rad(e[3]) * flip + turn, COIN_SCALE * e[4] * grow):
			n += 1
	return n


## Axe d'un tunnel au sol, du centre de la salle `from` à celui de la salle `id`.
func _tunnel_path(id: int) -> PackedVector3Array:
	var room := -1
	for i in _l.prims.size():
		if _l.prims[i].type == CaveLayout.ROOM:
			room += 1
			if room == id:
				var p := _l.prims[i + 1]
				var q := _l.prims[i + 2]
				var down := Vector3.UP * p.r.x * 0.62
				return PackedVector3Array([p.a - down, p.b - down, q.b - down])
	return PackedVector3Array()


## Ligne brisée -> points tous les 1 m environ, virages arrondis.
static func _smooth(line: PackedVector3Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.1
	for i in line.size():
		var h := Vector3.ZERO
		if i > 0 and i < line.size() - 1:
			h = (line[i + 1] - line[i - 1]).normalized() * minf(line[i].distance_to(line[i - 1]), line[i].distance_to(line[i + 1])) * 0.33
		c.add_point(line[i], -h, h)
	return c


## Une voie par strate, entre deux salles sans camp ni sortie au milieu ; un wagonnet attend au bout.
func _rails() -> void:
	var camp := 0
	var last := 0
	for r in _l.rooms:
		if r.kind == "camp": camp = r.id
		if r.kind == "exit": last = r.id
	var lo := 0
	var hi := camp - 1
	if last - camp > 3 and _rng.randf() < 0.5:
		lo = camp + 1
		hi = last - 1
	hi = mini(hi, lo + 3)
	if hi <= lo:
		return
	var line := PackedVector3Array()
	for i in range(lo + 1, hi + 1):
		var t := _tunnel_path(i)
		if line.is_empty():
			line.append(t[0])
		line.append(t[1])
		line.append(t[2])
	# Bout de voie : une impasse contre un mur de la dernière salle, hors du passage.
	var end: Dictionary = _l.rooms[hi]
	var siding := false
	for i in 24:
		var w := _wall(end, i * 2.399)
		if w.is_empty() or lane_distance(w.pos + w.out * 1.1) < 1.6 or covers(w.pos + w.out * 1.4, 0.7):
			continue
		var into: Vector3 = (line[-1] - line[-2]).normalized()
		if into.dot(-w.out) > 0.15:
			line.append(w.pos + w.out * 1.35)
			siding = true
			break
	var c := _smooth(line)
	var total := c.get_baked_length()
	var s := 2.6 if lo == 0 else 0.8
	var prev := ground(c.sample_baked(s))
	var tail := Transform3D()
	var tail_gap := INF
	while s + 1.0 < total:
		s += 0.99
		var next := ground(c.sample_baked(s))
		var d := next - prev
		var mid := (prev + next) * 0.5
		if absf(d.y) < 0.75 and d.length() > 0.5 and not _near_ore(mid):
			# Un bout de rail repose sur les deux points qu'il partage avec ses voisins : la voie est continue.
			var z := d.normalized()
			var x := Vector3.UP.cross(z).normalized()
			var t := Transform3D(Basis(x, z.cross(x), z * minf(d.length() / 0.99, 1.25)), mid + Vector3.UP * (0.015 + clampf((ground(mid).y - mid.y) * 0.7, -0.07, 0.05)))
			var dice := _rng.randf()
			var near_end := siding and total - s < 7.0
			if dice > 0.07 or near_end:
				_put("rail_casse" if dice < 0.14 and not near_end else "rail", t)
				_reserve(mid, 0.45)
				# Le wagonnet s'arrête là où la voie colle le mieux au sol.
				var gap := absf(t.origin.y - ground(t.origin).y)
				if near_end and gap < tail_gap:
					tail_gap = gap
					tail = t
		prev = next
	if siding and tail_gap < 0.09:
		_put("wagonnet", tail.orthonormalized() * Transform3D(Basis(), Vector3(0, 0.07, 0)))
		_reserve(tail.origin, 0.75)


func _near_ore(p: Vector3) -> bool:
	for o in _l.ores:
		if o.pos.distance_to(p) < 1.0:
			return true
	return false


## Étais dans l'axe des tunnels, lanterne pendue sous la poutre.
func _props(def: Dictionary) -> void:
	for r in _l.rooms:
		if r.from < 0 or r.id % 2 == 0:
			continue
		var path := _tunnel_path(r.id)
		var c := _smooth(path)
		for f: float in [0.5, 0.42, 0.6]:
			var o := c.get_baked_length() * f
			var p := c.sample_baked(o)
			var dir := c.sample_baked(o + 0.4) - c.sample_baked(o - 0.4)
			dir = Vector3(dir.x, 0, dir.z).normalized()
			if _l.sample(p + Vector3.UP * 0.9) > -0.9:
				continue
			var x := Vector3.UP.cross(dir)
			var gl := ground(p - x * 0.9)
			var gr := ground(p + x * 0.9)
			if absf(gl.y - gr.y) > 0.5:
				continue
			var g := Vector3(p.x, minf(gl.y, gr.y) - 0.04, p.z)
			var t := Transform3D(Basis(x, Vector3.UP, dir).scaled_local(Vector3.ONE * 0.95), g)
			_put("etai", t)
			_put("lanterne_susp", t * Transform3D(Basis(), Vector3(0.5 if r.id % 4 == 1 else -0.5, 2.13, 0)))
			break
