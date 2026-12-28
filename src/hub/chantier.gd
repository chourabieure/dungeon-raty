class_name Chantier
extends RefCounted
## Règles de l'atelier : creuser, bâtir, paver, transformer. Données pures, aucune scène, aucun hasard :
## l'hôte appelle act(), les autres reçoivent l'état. Tout se joue sur une grille de cases de 2 m ("x,z").
##
##   chantier = {dug: {"x,z": 1}, floors: {"x,z": niveau}, built: [{id, type, x, z, rot, lvl, slot?}], next}
##   act(w, action) avec w = {chantier, stock, money, shelf, crafted}. Refus = {ok: false, why} et rien n'a bougé.

const CELL := 2.0
const X0 := -17
const Z0 := -13
## Plan d'origine. # roche, . boyau bas, o grotte haute, P descente, E N S routes de la surface, ~ eau, * caverne oubliée.
const PLAN := [
	"###################################",
	"####################N##############",
	"###################...#############",
	"###################...#############",
	"######**###########################",
	"######***################**########",
	"#######*################***########",
	"###################################",
	"###################################",
	"###################################",
	"###############....################",
	"#############..oooo.###############",
	"############...ooooo.#######...E###",
	"###########P..ooooooo########.#####",
	"#############.oooooo..####....#####",
	"###############oooo.#.#..#.########",
	"################..###...#..########",
	"#######################...#########",
	"###################################",
	"####**#############################",
	"####***############################",
	"#####*######...############***#####",
	"###########.....##########****#####",
	"##########S.....###########**######",
	"##########~~~~~~~##################",
	"##########~~~~~~###################",
	"###################################",
]
## Poches dans la roche : [ressource, x, z, rayon, quantité par case]. Leurs traces se voient sur les parois.
const POCHES := [
	["argile", -4, -4, 1.9, 3], ["charbon", 6, -4, 1.8, 3], ["bronze", 0, 6, 1.5, 2], ["bois", -4, 4, 1.6, 2], ["quartz", 7, 6, 1.6, 2], ["argile", 10, 4, 1.7, 3],
	["fer", -8, -2, 1.6, 2], ["sel", -9, 5, 1.6, 2], ["charbon", -9, 2, 1.4, 3], ["fer", 9, -7, 1.7, 2], ["emeraude", 2, -7, 0.8, 1], ["argent", -11, -4, 1.4, 2],
	["quartz", -3, -9, 1.6, 3], ["saphir", 13, 5, 0.9, 1], ["cristal", 12, -10, 1.3, 2], ["argent", 5, 10, 1.5, 2], ["rubis", -13, 1, 0.8, 1], ["mithril", -14, 9, 1.3, 1], ["diamant", 15, 10, 0.8, 1],
]
const VOISINS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CENTRE := Vector2i(0, 0)


# --- Géométrie --------------------------------------------------------------------------------------------------------

static func key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


static func cell(k: String) -> Vector2i:
	return Vector2i(k.get_slice(",", 0).to_int(), k.get_slice(",", 1).to_int())


static func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))


static func pos(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL, 0, c.y * CELL)


static func plan(c: Vector2i) -> String:
	var z := c.y - Z0
	var x := c.x - X0
	return PLAN[z][x] if z >= 0 and z < PLAN.size() and x >= 0 and x < PLAN[0].length() else "#"


## Case qu'on n'a pas le droit d'ouvrir : le bord du monde.
static func edge(c: Vector2i) -> bool:
	return c.x <= X0 + 1 or c.y <= Z0 + 0 or c.x >= -X0 - 1 or c.y >= -Z0 - 1


static func is_open(st: Dictionary, c: Vector2i) -> bool:
	return plan(c) != "#" or st.dug.has(key(c))


## Hauteur de plafond d'une case ouverte.
static func height(c: Vector2i) -> float:
	match plan(c):
		"o": return 4.7
		"*", "~", "S", "N", "E": return 4.4
	return 3.0


## Niveau du sol : seul le lac descend plus bas.
static func depth(c: Vector2i) -> float:
	return -0.75 if plan(c) == "~" else 0.0


## Pioche requise : la roche durcit en s'éloignant du camp.
static func hardness(c: Vector2i) -> int:
	var d := Vector2(c).length()
	return 1 if d < 8.0 else (2 if d < 12.5 else 3)


## Ce que cache une case de roche : {} ou {id, n}.
static func pocket(c: Vector2i) -> Dictionary:
	for p: Array in POCHES:
		if Vector2(c.x - p[1], c.y - p[2]).length() <= p[3]:
			return {"id": p[0], "n": p[4]}
	return {}


static func _rot(v: Vector2i, rot: int) -> Vector2i:
	match posmod(rot, 4):
		1: return Vector2i(v.y, -v.x)
		2: return -v
		3: return Vector2i(-v.y, v.x)
	return v


## Cases occupées. L'avant regarde +Z à rot 0 ; un quart de tour amène +Z sur +X, comme rotation.y.
static func cells(type: String, x: int, z: int, _rot_: int) -> Array[Vector2i]:
	var t: Array = Db.BUILDS[type].taille
	var out: Array[Vector2i] = []
	for i in int(t[0]):
		for j in int(t[1]):
			out.append(Vector2i(x + i, z + j))
	return out


## Case(s) devant le meuble, où l'on se tient pour s'en servir.
static func front(type: String, x: int, z: int, rot: int) -> Array[Vector2i]:
	var t: Array = Db.BUILDS[type].taille
	var d := _rot(Vector2i(0, 1), rot)
	var out: Array[Vector2i] = []
	for c in cells(type, x, z, rot):
		var n := c + d
		if n.x < x or n.y < z or n.x >= x + int(t[0]) or n.y >= z + int(t[1]):
			out.append(n)
	return out


static func centre(b: Dictionary) -> Vector3:
	var t: Array = Db.BUILDS[b.type].taille
	return Vector3((b.x + (t[0] - 1) * 0.5) * CELL, 0, (b.z + (t[1] - 1) * 0.5) * CELL)


static func reserved(c: Vector2i) -> bool:
	return plan(c) in ["P", "E", "N", "S", "~"]


# --- État neuf et anciennes sauvegardes -------------------------------------------------------------------------------

static func fresh() -> Dictionary:
	var st := {"dug": {}, "floors": {}, "built": [], "next": 1}
	for b: Array in [["forge", -2, -3, 0], ["feu", 0, 0, 0], ["tente", -3, 1, 1], ["coffre", 1, -3, 0], ["perso", -2, 2, 2], ["comptoir", 2, 0, 1], ["etal", 2, 2, 2], ["provisions", 0, 2, 2]]:
		_place(st, b[0], b[1], b[2], b[3])
	return st


static func fresh_shelf() -> Array:
	return [null, null]


static func repair(w: Dictionary) -> void:
	var st: Dictionary = w.chantier
	if not st.has("built"):
		w.chantier = fresh()
		st = w.chantier
	var n := slots(st)
	while w.shelf.size() > n:
		_unshelve(w, w.shelf.pop_back())
	while w.shelf.size() < n:
		w.shelf.append(null)


static func slots(st: Dictionary) -> int:
	var n := 0
	for b: Dictionary in st.built:
		n += int(Db.BUILDS[b.type].get("places", 0))
	return n


static func _unshelve(w: Dictionary, it: Variant) -> void:
	if it:
		var back: Dictionary = it.duplicate()
		back.erase("price")
		w.crafted.append(back)


static func _place(st: Dictionary, type: String, x: int, z: int, rot: int) -> Dictionary:
	var b := {"id": st.next, "type": type, "x": x, "z": z, "rot": rot, "lvl": 0}
	if Db.BUILDS[type].has("places"):
		b.slot = slots(st)
	st.next += 1
	st.built.append(b)
	return b


# --- Lecture ----------------------------------------------------------------------------------------------------------

static func by_id(st: Dictionary, id: int) -> Dictionary:
	for b: Dictionary in st.built:
		if b.id == id:
			return b
	return {}


static func first(st: Dictionary, type: String) -> Dictionary:
	for b: Dictionary in st.built:
		if b.type == type:
			return b
	return {}


static func count(st: Dictionary, type: String) -> int:
	return st.built.filter(func(b: Dictionary) -> bool: return b.type == type).size()


## Meuble posé sur une case, ou {}. Un tapis ou une lanterne n'empêche pas de marcher, mais occupe la case.
static func at(st: Dictionary, c: Vector2i) -> Dictionary:
	for b: Dictionary in st.built:
		if c in cells(b.type, b.x, b.z, b.rot):
			return b
	return {}


## Le meuble (et la place dedans) qui porte une place de vitrine : [meuble, 0 ou 1].
static func slot_owner(st: Dictionary, i: int) -> Array:
	for b: Dictionary in st.built:
		if b.has("slot") and i >= b.slot and i < b.slot + int(Db.BUILDS[b.type].places):
			return [b, i - int(b.slot)]
	return []


static func _solid(st: Dictionary) -> Dictionary:
	var out := {}
	for b: Dictionary in st.built:
		if not Db.BUILDS[b.type].get("passe", false):
			for c in cells(b.type, b.x, b.z, b.rot):
				out[c] = true
	return out


static func points(st: Dictionary) -> float:
	var p: float = st.dug.size() * 0.4 + st.floors.size() * 0.25
	for b: Dictionary in st.built:
		p += Db.BUILDS[b.type].pts * (1.0 + b.lvl)
	return p


static func rank(st: Dictionary) -> int:
	var p := points(st)
	var r := 0
	for i in Db.RANGS.size():
		if p >= Db.RANGS[i].pts:
			r = i
	return r


## Charme : chaque exemplaire supplémentaire du même meuble compte un peu moins.
static func charm(st: Dictionary) -> float:
	var sum := 0.0
	var seen := {}
	for b: Dictionary in st.built:
		var v: float = Db.BUILDS[b.type].get("charme", 0)
		if v > 0.0:
			sum += v * (1.0 + b.lvl) * pow(0.75, seen.get(b.type, 0))
			seen[b.type] = seen.get(b.type, 0) + 1
	return sum


static func patience(st: Dictionary) -> float:
	var s := 28.0
	for b: Dictionary in st.built:
		s += Db.BUILDS[b.type].get("patience", 0) + (12.0 if b.type == "comptoir" else 0.0) * b.lvl
	return minf(s, 90.0)


## Chemin le plus rapide entre deux cases libres (Dijkstra, les routes pavées coûtent moins). [] si aucun.
static func path(st: Dictionary, from: Vector2i, to: Vector2i, solid := {}) -> Array[Vector2i]:
	var block: Dictionary = solid if solid else _solid(st)
	var out: Array[Vector2i] = []
	var cost := {from: 0.0}
	var prev := {}
	var open := [from]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if cost[open[i]] < cost[open[bi]]:
				bi = i
		var c: Vector2i = open[bi]
		open.remove_at(bi)
		if c == to:
			while c != from:
				out.push_front(c)
				c = prev[c]
			out.push_front(from)
			return out
		for d in VOISINS:
			var n := c + d
			if not is_open(st, n) or plan(n) == "~" or (block.has(n) and n != to):
				continue
			var k: float = cost[c] + 1.0 / (Db.ROUTES[int(st.floors.get(key(n), 0))].get("vitesse", 1.0) as float)
			if not cost.has(n) or k < cost[n] - 0.0001:
				if not cost.has(n):
					open.append(n)
				cost[n] = k
				prev[n] = c
	return out


static func entry_cell(id: String) -> Vector2i:
	var mark: String = {"est": "E", "nord": "N", "sud": "S"}[id]
	for z in PLAN.size():
		var x: int = PLAN[z].find(mark)
		if x >= 0:
			return Vector2i(x + X0, z + Z0)
	return CENTRE


## Cases où l'on peut poser le pied depuis `from`.
static func reach(st: Dictionary, from: Vector2i, solid: Dictionary) -> Dictionary:
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in VOISINS:
			var n := c + d
			if not seen.has(n) and is_open(st, n) and plan(n) != "~" and not solid.has(n):
				seen[n] = true
				todo.append(n)
	return seen


## Case où les clients viennent payer.
static func till(st: Dictionary) -> Variant:
	var b := first(st, "comptoir")
	return front(b.type, b.x, b.z, b.rot)[0] if b else null


## Une ligne par route : {id, open, path, sol 0..1, lumiere 0..1, flux}.
static func routes(st: Dictionary) -> Array:
	var out := []
	var to: Variant = till(st)
	var solid := _solid(st)
	var lamps: Array[Vector2i] = []
	for b: Dictionary in st.built:
		if Db.BUILDS[b.type].get("lumiere", false):
			lamps.append(Vector2i(b.x, b.z))
	for id: String in Db.ENTREES:
		var p: Array[Vector2i] = []
		if to != null:
			p = path(st, entry_cell(id), to, solid)
		var r := {"id": id, "open": not p.is_empty(), "path": p, "sol": 0.0, "lumiere": 0.0, "flux": 0.0}
		if r.open:
			for c in p:
				r.sol += int(st.floors.get(key(c), 0)) / 3.0
				if lamps.any(func(l: Vector2i) -> bool: return maxi(absi(l.x - c.x), absi(l.y - c.y)) <= 3):
					r.lumiere += 1.0
			r.sol /= p.size()
			r.lumiere /= p.size()
			r.flux = Db.ENTREES[id].flux * (0.55 + 1.5 * r.sol + 0.6 * r.lumiere) * clampf(18.0 / p.size(), 0.5, 1.3)
		out.append(r)
	return out


## Aventuriers attendus à la prochaine ouverture.
static func visitors(st: Dictionary, lines := []) -> int:
	var f := 0.0
	for r: Dictionary in lines if lines else routes(st):
		f += r.flux
	if f <= 0.0:
		return 0
	return clampi(roundi(f + charm(st) * 0.14), 2, Db.RANGS[rank(st)].clients)


# --- Prix -------------------------------------------------------------------------------------------------------------

static func missing(w: Dictionary, cost: Dictionary) -> Dictionary:
	var out := {}
	for k: String in cost:
		var have: int = w.money if k == "or" else w.stock.get(k, 0)
		if have < cost[k]:
			out[k] = cost[k] - have
	return out


static func why_missing(m: Dictionary) -> String:
	var parts := []
	for k: String in m:
		parts.append("%d or" % m[k] if k == "or" else "%d × %s" % [m[k], Db.item_name(k).to_lower()])
	return "Il manque " + ", ".join(parts)


static func _pay(w: Dictionary, cost: Dictionary, sign_ := -1) -> void:
	for k: String in cost:
		if k == "or":
			w.money += sign_ * int(cost[k])
			continue
		w.stock[k] = w.stock.get(k, 0) + sign_ * int(cost[k])
		if w.stock[k] <= 0:
			w.stock.erase(k)


## Matériaux rendus au démontage : la moitié, jamais l'or.
static func refund(b: Dictionary) -> Dictionary:
	var out := {}
	for l in int(b.lvl) + 1:
		var cost: Dictionary = Db.BUILDS[b.type].cout[l]
		for k: String in cost:
			if k != "or" and cost[k] / 2 > 0:
				out[k] = out.get(k, 0) + int(cost[k]) / 2
	return out


# --- Actions ----------------------------------------------------------------------------------------------------------

static func _no(why: String) -> Dictionary:
	return {"ok": false, "why": why}


static func act(w: Dictionary, a: Dictionary) -> Dictionary:
	match str(a.get("do", "")):
		"dig": return _dig(w, _cell_of(a), int(a.get("pick", 1)))
		"build": return _build(w, str(a.get("type", "")), int(a.get("x", 0)), int(a.get("z", 0)), posmod(int(a.get("rot", 0)), 4))
		"move": return _move(w, int(a.get("id", 0)), int(a.get("x", 0)), int(a.get("z", 0)), posmod(int(a.get("rot", 0)), 4))
		"remove": return _remove(w, int(a.get("id", 0)))
		"raise": return _raise(w, int(a.get("id", 0)))
		"pave": return _pave(w, _cell_of(a), int(a.get("lvl", 1)))
		"make": return _make(w, str(a.get("poste", "")), int(a.get("r", 0)), int(a.get("n", 1)))
		"gem": return _gem(w, a.get("it"), str(a.get("gem", "")))
	return _no("Action inconnue")


static func _cell_of(a: Dictionary) -> Vector2i:
	return Vector2i(int(a.get("x", 0)), int(a.get("z", 0)))


static func can_dig(st: Dictionary, c: Vector2i, pick: int) -> String:
	if is_open(st, c):
		return "Déjà creusé"
	if edge(c):
		return "La montagne ne va pas plus loin"
	if not VOISINS.any(func(d: Vector2i) -> bool: return is_open(st, c + d)):
		return "Trop loin dans la roche"
	if pick < hardness(c):
		return "Roche trop dure : pioche niveau %d" % hardness(c)
	return ""


static func _dig(w: Dictionary, c: Vector2i, pick: int) -> Dictionary:
	var st: Dictionary = w.chantier
	var why := can_dig(st, c, pick)
	if why:
		return _no(why)
	st.dug[key(c)] = 1
	var got := {"pierre": 1 + hardness(c)}
	var p := pocket(c)
	if p:
		got[p.id] = got.get(p.id, 0) + p.n
	_pay(w, got, 1)
	return {"ok": true, "got": got}


## Texte du refus, ou "". `skip` = meuble ignoré (celui qu'on déplace).
static func can_place(st: Dictionary, type: String, x: int, z: int, rot: int, skip := 0) -> String:
	var own := cells(type, x, z, rot)
	for c in own:
		if not is_open(st, c):
			return "Il faut d'abord creuser ici"
		if reserved(c):
			return "On ne bouche pas le passage"
		var o := at(st, c)
		if o and o.id != skip:
			return "La place est prise"
	# Les routes et l'accès à chaque meuble doivent rester ouverts.
	var before := _solid(st)
	var after := {}
	for b: Dictionary in st.built:
		if b.id != skip and not Db.BUILDS[b.type].get("passe", false):
			for c in cells(b.type, b.x, b.z, b.rot):
				after[c] = b.id
	var solid: bool = not Db.BUILDS[type].get("passe", false)
	if solid:
		for c in own:
			after[c] = -1
	var hub := _puits_front()
	var was := reach(st, hub, before)
	var now := reach(st, hub, after)
	for id: String in Db.ENTREES:
		if was.has(entry_cell(id)) and not now.has(entry_cell(id)):
			return "Ça couperait la route"
	if solid and not front(type, x, z, rot).any(func(c: Vector2i) -> bool: return now.has(c)):
		return "L'avant doit rester accessible"
	for b: Dictionary in st.built:
		if b.id != skip and not Db.BUILDS[b.type].get("passe", false):
			var f := front(b.type, b.x, b.z, b.rot)
			if f.any(func(c: Vector2i) -> bool: return was.has(c)) and not f.any(func(c: Vector2i) -> bool: return now.has(c)):
				return "Ça boucherait l'accès : %s" % Db.BUILDS[b.type].name.to_lower()
	return ""


static func _puits_front() -> Vector2i:
	for z in PLAN.size():
		var x: int = PLAN[z].find("P")
		if x >= 0:
			return Vector2i(x + X0 + 1, z + Z0)
	return CENTRE


static func can_afford(w: Dictionary, type: String) -> String:
	var d: Dictionary = Db.BUILDS[type]
	if rank(w.chantier) < d.get("rang", 0):
		return "Rang requis : %s" % Db.RANGS[d.rang].name
	if count(w.chantier, type) >= d.max:
		return "Tu en as déjà assez" if d.max > 1 else "Un seul suffit"
	var m := missing(w, d.cout[0])
	return why_missing(m) if m else ""


static func _build(w: Dictionary, type: String, x: int, z: int, rot: int) -> Dictionary:
	if not Db.BUILDS.has(type):
		return _no("Plan inconnu")
	var why := can_afford(w, type)
	if why == "":
		why = can_place(w.chantier, type, x, z, rot)
	if why:
		return _no(why)
	_pay(w, Db.BUILDS[type].cout[0])
	var b := _place(w.chantier, type, x, z, rot)
	for i in int(Db.BUILDS[type].get("places", 0)):
		w.shelf.append(null)
	return {"ok": true, "id": b.id}


static func _move(w: Dictionary, id: int, x: int, z: int, rot: int) -> Dictionary:
	var b := by_id(w.chantier, id)
	if b.is_empty():
		return _no("Ce meuble n'est plus là")
	var why := can_place(w.chantier, b.type, x, z, rot, id)
	if why:
		return _no(why)
	b.x = x
	b.z = z
	b.rot = rot
	return {"ok": true, "id": id}


static func _remove(w: Dictionary, id: int) -> Dictionary:
	var st: Dictionary = w.chantier
	var b := by_id(st, id)
	if b.is_empty():
		return _no("Ce meuble n'est plus là")
	if b.type in ["forge", "comptoir"]:
		return _no("Impossible de s'en passer. Déplace-le plutôt")
	if b.has("slot"):
		var n := int(Db.BUILDS[b.type].places)
		for i in n:
			_unshelve(w, w.shelf.pop_at(b.slot))
		for o: Dictionary in st.built:
			if o.has("slot") and o.slot > b.slot:
				o.slot -= n
	var back := refund(b)
	_pay(w, back, 1)
	st.built.erase(b)
	return {"ok": true, "got": back}


static func _raise(w: Dictionary, id: int) -> Dictionary:
	var b := by_id(w.chantier, id)
	if b.is_empty():
		return _no("Ce meuble n'est plus là")
	var costs: Array = Db.BUILDS[b.type].cout
	if b.lvl + 1 >= costs.size():
		return _no("Au maximum")
	var m := missing(w, costs[b.lvl + 1])
	if m:
		return _no(why_missing(m))
	_pay(w, costs[b.lvl + 1])
	b.lvl += 1
	return {"ok": true, "id": id}


static func can_pave(w: Dictionary, c: Vector2i, lvl: int) -> String:
	var st: Dictionary = w.chantier
	if lvl < 1 or lvl >= Db.ROUTES.size():
		return "Sol inconnu"
	if rank(st) < Db.ROUTES[lvl].rang:
		return "Rang requis : %s" % Db.RANGS[Db.ROUTES[lvl].rang].name
	if not is_open(st, c):
		return "Il faut d'abord creuser ici"
	if plan(c) in ["P", "~"]:
		return "Pas ici"
	if int(st.floors.get(key(c), 0)) >= lvl:
		return "Déjà fait"
	var m := missing(w, Db.ROUTES[lvl].cout)
	return why_missing(m) if m else ""


static func _pave(w: Dictionary, c: Vector2i, lvl: int) -> Dictionary:
	var why := can_pave(w, c, lvl)
	if why:
		return _no(why)
	_pay(w, Db.ROUTES[lvl].cout)
	w.chantier.floors[key(c)] = lvl
	return {"ok": true}


static func _make(w: Dictionary, poste: String, r: int, n: int) -> Dictionary:
	if not Db.POSTES.has(poste) or count(w.chantier, poste) == 0 or r < 0 or r >= Db.POSTES[poste].size() or n < 1 or n > 99:
		return _no("Poste introuvable")
	var rec: Dictionary = Db.POSTES[poste][r]
	var cost := {}
	for k: String in rec.de:
		cost[k] = rec.de[k] * n
	var m := missing(w, cost)
	if m:
		return _no(why_missing(m))
	_pay(w, cost)
	var got := {rec.vers: rec.n * n}
	_pay(w, got, 1)
	return {"ok": true, "got": got}


static func _gem(w: Dictionary, it: Variant, gem: String) -> Dictionary:
	if count(w.chantier, "sertissage") == 0:
		return _no("Il faut une table de sertissage")
	if not it is Dictionary or not Db.ITEMS.get(gem, {}).has("gem"):
		return _no("Gemme inconnue")
	if w.stock.get(gem, 0) < 1:
		return _no("Plus de gemme")
	for c: Dictionary in w.crafted:
		if c.recipe == it.get("recipe") and c.metal == it.get("metal") and c.quality == int(it.get("quality", -1)) and c.get("gem", "") == "":
			_pay(w, {gem: 1})
			c.gem = gem
			return {"ok": true}
	return _no("Cet objet n'est plus là")
