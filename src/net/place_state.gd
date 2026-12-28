class_name PlaceState
extends RefCounted
## Ce qui a changé dans un lieu depuis que quelqu'un y est : trous, filons entamés, butin au sol, monstres morts, choses faites.
## Tenu par l'hôte dans Shared("lieux"), donc identique pour tous, y compris pour celui qui arrive en cours de route.
## Un lieu repart à neuf quand on y entre alors qu'il était vide.
##
##   {"grotte:0": {graine, creuse: [[x, y, z, r, qui]], coups: {clé: pv restants}, butin: {n: {quoi, p, v}}, morts: {n: [x, y, z]}, faits: {clé: 1}}}

const KEY := "lieux"

static var _next := 0


static func register() -> void:
	Shared.declare(KEY, {}, false)
	Net.place_opened.connect(_open)
	Shared.on("creuser", func(who: int, a: Dictionary) -> bool:
		var p: Array = a.p
		_need(a.lieu)
		Shared.append(KEY, [a.lieu, "creuse"], [snappedf(p[0], 0.01), snappedf(p[1], 0.01), snappedf(p[2], 0.01), clampf(snappedf(a.r, 0.01), 0.2, 3.0), who])
		return true)
	Shared.on("coup", _host_strike)
	Shared.on("butin", func(_w: int, a: Dictionary) -> bool:
		_need(a.lieu)
		_host_loot(a.lieu, a.objets)
		return true)
	Shared.on("ramasser", func(_w: int, a: Dictionary) -> Variant:
		var it: Variant = Shared.at(KEY, [a.lieu, "butin", a.n])
		if it == null:
			return null
		Shared.patch(KEY, [a.lieu, "butin", a.n], null)
		if it.quoi == "or":
			Shared.add("money", [], 1)
		return it.quoi)
	Shared.on("mort", func(_w: int, a: Dictionary) -> bool:
		if Shared.at(KEY, [a.lieu, "morts", a.n]) != null:
			return false
		_need(a.lieu)
		Shared.patch(KEY, [a.lieu, "morts", a.n], a.dir)
		_host_loot(a.lieu, a.objets)
		return true)
	Shared.on("fait", func(_w: int, a: Dictionary) -> bool:
		if Shared.at(KEY, [a.lieu, "faits", a.k]) != null:
			return false
		_need(a.lieu)
		Shared.patch(KEY, [a.lieu, "faits", a.k], 1)
		return true)


static func _blank() -> Dictionary:
	return {"graine": hash(Vector2i(Game.seed_base, Game.day)), "creuse": [], "coups": {}, "butin": {}, "morts": {}, "faits": {}}


static func _open(place: String) -> void:
	Shared.patch(KEY, place, _blank())


static func _need(place: String) -> void:
	if not Shared.read(KEY).has(place):
		_open(place)


static func _host_strike(_w: int, a: Dictionary) -> float:
	_need(a.lieu)
	var left: float = Shared.at(KEY, [a.lieu, "coups", a.k], minf(a.pv, 200.0))
	if left <= 0.0:
		return 0.0
	left = maxf(0.0, left - a.degats)
	Shared.patch(KEY, [a.lieu, "coups", a.k], left)
	if left <= 0.0:
		_host_loot(a.lieu, a.objets)
	return left


static func _host_loot(place: String, items: Array) -> void:
	for it: Array in items.slice(0, 40):
		_next += 1
		Shared.patch(KEY, [place, "butin", str(_next)], {"quoi": str(it[0]), "p": it[1], "v": it[2]})


# --- Côté joueur ------------------------------------------------------------------------------------------------------

static func seed_of(place: String) -> int:
	return Shared.at(KEY, [place, "graine"], hash(Vector2i(Game.seed_base, Game.day)))


static func digs(place: String) -> Array:
	return Shared.at(KEY, [place, "creuse"], [])


## Points de vie restants d'un filon ou d'un nœud, ou `full` s'il est intact.
static func left(place: String, k: String, full: float) -> float:
	return Shared.at(KEY, [place, "coups", k], full)


static func is_dead(place: String, n: int) -> bool:
	return Shared.at(KEY, [place, "morts", str(n)]) != null


static func done(place: String, k: String) -> bool:
	return Shared.at(KEY, [place, "faits", k]) != null


static func dig(place: String, p: Vector3, r: float) -> void:
	Shared.ask("creuser", {"lieu": place, "p": [p.x, p.y, p.z], "r": r})


## Un coup sur un filon. `loot` (voir loot_at) tombe s'il casse. Le résultat arrive par Shared.changed ["lieu", "coups", clé].
static func strike(place: String, k: String, full: float, dmg: float, loot: Array) -> void:
	Shared.ask("coup", {"lieu": place, "k": k, "pv": full, "degats": dmg, "objets": loot})


## Une chose qui n'arrive qu'une fois (cueillir, allumer le camp). `then(true)` pour le premier.
static func do_once(place: String, k: String, then := Callable()) -> void:
	Shared.ask("fait", {"lieu": place, "k": k}, then)


static func drop(place: String, items: Array) -> void:
	Shared.ask("butin", {"lieu": place, "objets": items})


## Un objet qui jaillit : [quoi, position, vitesse].
static func loot_at(what: String, pos: Vector3, dir: Vector3) -> Array:
	var v := dir * randf_range(1.5, 3.0) + Vector3(randf_range(-1.5, 1.5), randf_range(1.5, 3.2), randf_range(-1.5, 1.5))
	return [what, [pos.x, pos.y, pos.z], [v.x, v.y, v.z]]


static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
