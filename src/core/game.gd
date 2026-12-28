extends Node
## La partie en cours. Deux moitiés :
##   le monde, commun à tous et tenu par l'hôte (dans Shared) : caisse, jour, réserve, pièces forgées, vitrine, chantier, profondeur ;
##   le gobelin, personnel (ici) : sac, besace, équipement, coffre, carnet. Chaque joueur retrouve le sien en revenant.
## Lire librement. Pour changer le monde, passer par les fonctions : elles demandent à l'hôte.

const SHELF := 6
const WORLD := {"money": 60, "day": 1, "stock": {}, "crafted": [], "shelf": [null, null, null, null, null, null], "taken": {}, "price_memory": {}, "deepest": 0, "seed_base": 1, "chantier": {}}
const PERSO := {"bag": {}, "pouch": {"ration": 2, "fagot": 1}, "chest": {}, "levels": {"pioche": 0, "arme": 0, "armure": 0, "sac": 0, "lanterne": 0, "bottes": 0}, "bestiary": {}, "codex": {}, "seen_intro": false}
const AUTOSAVE := 20.0
const PUSH_EVERY := 1.5

# --- Le monde. L'affectation directe est réservée à l'hôte (et aux tests). ---
var money: int:
	get: return Shared.data.money
	set(v): Shared.write("money", v)
var day: int:
	get: return Shared.data.day
	set(v): Shared.write("day", v)
## Réserve commune : minerai et ingrédients rapportés. id -> quantité
var stock: Dictionary:
	get: return Shared.data.stock
	set(v): Shared.write("stock", v)
## Objets forgés invendus : [{recipe, metal, quality}]
var crafted: Array:
	get: return Shared.data.crafted
	set(v): Shared.write("crafted", v)
## Objets en vitrine : null ou {recipe, metal, quality, price}
var shelf: Array:
	get: return Shared.data.shelf
	set(v): Shared.write("shelf", v)
## Ce que les clients portent au comptoir : emplacement -> objet. Rien ne se perd si la forge se vide ou si le jeu s'arrête.
var taken: Dictionary:
	get: return Shared.data.taken
	set(v): Shared.write("taken", v)
## Prix accepté/refusé par type : "epee/fer/2" -> {ok, non}
var price_memory: Dictionary:
	get: return Shared.data.price_memory
	set(v): Shared.write("price_memory", v)
var deepest: int:
	get: return Shared.data.deepest
	set(v): Shared.write("deepest", v)
var seed_base: int:
	get: return Shared.data.seed_base
	set(v): Shared.write("seed_base", v)
## Atelier creusé dans la roche, décrit par Chantier.
var chantier: Dictionary:
	get: return Shared.data.chantier
	set(v): Shared.write("chantier", v)

# --- Le gobelin ---
## Sac pendant une descente. id -> quantité (minerai compté dans la capacité)
var bag := {}
## Provisions emportées. id -> quantité
var pouch := {}
## Coffre personnel : id -> quantité, ou "recette/métal/qualité" -> quantité pour un objet forgé.
var chest := {}
var levels := {}
var bestiary := {}
## Collection du carnet : id d'objet -> 1, ou "recette/métal" -> meilleure qualité + 1. Les créatures restent dans `bestiary`.
var codex := {}
var seen_intro := false

var world_id := ""
var world_name := "La forge"
## Tous les gobelins déjà venus dans ce monde : uid -> {nom, perso}. Chez l'hôte.
var guests := {}
## Désactivé par les tests et les captures pour ne pas toucher la vraie partie.
var persist := true

var _paying := false
var _auto := 0.0
var _push := 0.0
var _pushed := 0


func _init() -> void:
	for k: String in PERSO:
		set(k, Shared._copy(PERSO[k]))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k: String in WORLD:
		Shared.declare(k, WORLD[k])
	seed_base = randi() % 1000000
	_register()
	Shared.changed.connect(func(k: String, _p: Array) -> void:
		if k == "money":
			Events.money_changed.emit(money)
		elif k == "stock":
			Events.bag_changed.emit())
	Shared.replaced.connect(func() -> void:
		Events.money_changed.emit(money)
		Events.bag_changed.emit())
	back_home()


func _process(delta: float) -> void:
	if Net.mode == Net.CLIENT:
		_push += delta
		if _push > PUSH_EVERY:
			_push = 0.0
			push_perso()
	elif Net.active():
		_auto += delta
		if _auto > AUTOSAVE:
			save_game()


# --- Actions chez l'hôte. Les arguments viennent d'un autre ordinateur : tout est vérifié. ----------------------------

func _register() -> void:
	Shared.on("or", func(_w: int, a: Dictionary) -> int: return Shared.add("money", [], int(a.n)))
	Shared.on("stock", func(_w: int, a: Dictionary) -> int: return Shared.add("stock", str(a.id), int(a.n)))
	Shared.on("payer", _host_pay)
	Shared.on("forge", func(_w: int, a: Dictionary) -> bool:
		if not _is_craft(a.get("it")):
			return false
		crafted.append(_craft_of(a.it))
		crafted = crafted
		return true)
	Shared.on("retirer_forge", func(_w: int, a: Dictionary) -> bool: return _host_take_craft(a.get("it")))
	Shared.on("exposer", func(_w: int, a: Dictionary) -> bool:
		var slot := int(a.slot)
		if slot < 0 or slot >= shelf.size() or shelf[slot] != null or not _host_take_craft(a.get("it")):
			return false
		var e := _craft_of(a.it)
		e.price = maxi(1, int(a.price))
		Shared.patch("shelf", slot, e)
		return true)
	Shared.on("deposer", func(_w: int, a: Dictionary) -> bool:
		var slot := int(a.slot)
		if slot < 0 or slot >= shelf.size() or shelf[slot] == null:
			return false
		var it: Dictionary = shelf[slot]
		Shared.patch("shelf", slot, null)
		crafted.append(_craft_of(it))
		crafted = crafted
		return true)
	Shared.on("prix", func(_w: int, a: Dictionary) -> bool:
		var slot := int(a.slot)
		if slot < 0 or slot >= shelf.size() or shelf[slot] == null:
			return false
		Shared.patch("shelf", [slot, "price"], maxi(1, int(a.price)))
		return true)
	# Un client prend l'objet en main, ou le repose.
	Shared.on("client_prend", func(_w: int, a: Dictionary) -> bool:
		var slot := int(a.slot)
		if slot < 0 or slot >= shelf.size() or shelf[slot] == null or taken.has(str(slot)):
			return false
		Shared.patch("taken", str(slot), shelf[slot])
		Shared.patch("shelf", slot, null)
		return true)
	Shared.on("client_repose", func(_w: int, a: Dictionary) -> bool: return _put_back(str(int(a.slot))))
	Shared.on("vendu", func(_w: int, a: Dictionary) -> int:
		var k := str(int(a.slot))
		if not taken.has(k):
			return 0
		var n := int(taken[k].price) + clampi(int(a.pourboire), 0, ceili(taken[k].price * 0.1))
		Shared.patch("taken", k, null)
		Shared.add("money", [], n)
		return n)
	Net.place_opened.connect(func(where: String) -> void:
		if where == "forge":
			_put_all_back())
	Shared.on("prix_vu", func(_w: int, a: Dictionary) -> bool:
		Shared.patch("price_memory", str(a.k), a.mem)
		return true)
	Shared.on("fin_journee", func(_w: int, _a: Dictionary) -> int:
		day += 1
		save_game()
		return day)
	Shared.on("profondeur", func(_w: int, a: Dictionary) -> bool:
		if int(a.i) > deepest and int(a.i) < Db.STRATA.size():
			deepest = int(a.i)
		return true)
	Shared.on("chantier", _host_chantier)


static func _is_craft(it: Variant) -> bool:
	return it is Dictionary and Db.RECIPES.has(it.get("recipe")) and Db.METALS.has(it.get("metal")) and int(it.get("quality", -1)) in range(Db.QUALITIES.size())


## Un objet forgé, sans rien d'autre que ce qui le décrit. `gem` seulement s'il est serti.
static func _craft_of(it: Dictionary) -> Dictionary:
	var c := {"recipe": it.recipe, "metal": it.metal, "quality": int(it.quality)}
	if Db.ITEMS.get(it.get("gem", ""), {}).has("gem"):
		c.gem = it.gem
	return c


func _put_back(k: String) -> bool:
	if not taken.has(k):
		return false
	var it: Dictionary = taken[k]
	var slot := int(k)
	Shared.patch("taken", k, null)
	if slot < shelf.size() and shelf[slot] == null:
		Shared.patch("shelf", slot, it)
	else:
		crafted.append(_craft_of(it))
		crafted = crafted
	return true


## La forge était vide : plus aucun client n'y fait la queue.
func _put_all_back() -> void:
	for k: String in taken.keys():
		_put_back(k)


func _host_take_craft(it: Variant) -> bool:
	if not _is_craft(it):
		return false
	for i in crafted.size():
		if crafted[i].recipe == it.recipe and crafted[i].metal == it.metal and crafted[i].quality == int(it.quality) and crafted[i].get("gem", "") == it.get("gem", ""):
			crafted.remove_at(i)
			crafted = crafted
			return true
	return false


func _host_pay(_w: int, a: Dictionary) -> bool:
	var cost: Dictionary = a.cost
	for k: String in cost:
		if int(cost[k]) < 0 or (money if k == "or" else stock.get(k, 0)) < int(cost[k]):
			return false
	for k: String in cost:
		if k == "or":
			Shared.add("money", [], -int(cost[k]))
		else:
			Shared.add("stock", k, -int(cost[k]))
	return true


## Règles de construction (src/hub/chantier.gd), ou null tant qu'elles n'existent pas.
static func _rules() -> GDScript:
	var path := "res://src/hub/chantier.gd"
	return load(path) if ResourceLoader.exists(path) else null


func _host_chantier(_who: int, a: Dictionary) -> Dictionary:
	if _rules() == null or not a.get("action") is Dictionary:
		return {"ok": false, "why": ""}
	var w := {"chantier": chantier, "stock": stock, "money": money, "shelf": shelf, "crafted": crafted}
	var res: Dictionary = _rules().call("act", w, a.action)
	if res.get("ok", false):
		_write_back(w)
		Events.chantier_changed.emit(a.action)
		for i: int in Net.others():
			_chantier_done.rpc_id(i, a.action)
	return res


func _write_back(w: Dictionary) -> void:
	for k: String in w:
		set(k, w[k])


## Remet d'aplomb un monde d'avant l'atelier.
func _repair() -> void:
	if _rules() == null:
		return
	var w := {"chantier": chantier, "stock": stock, "money": money, "shelf": shelf, "crafted": crafted}
	_rules().call("repair", w)
	_write_back(w)


@rpc("authority", "call_remote", "reliable")
func _chantier_done(action: Dictionary) -> void:
	Events.chantier_changed.emit(action)


## Creuser, bâtir, paver… `then` reçoit la réponse de Chantier.act ({"ok": true, …} si accepté).
func chantier_do(action: Dictionary, then := Callable()) -> void:
	Shared.ask("chantier", {"action": action}, then)


# --- Monde ------------------------------------------------------------------------------------------------------------

func stat(id: String) -> float:
	return float(Db.UPGRADES[id].values[levels[id]])


func add_money(v: int) -> void:
	Shared.ask("or", {"n": v})


## Dépense {or, minerai…} dans la caisse et la réserve communes. `then(true)` si payé, false si quelqu'un est passé avant.
func pay(cost: Dictionary, then := Callable()) -> void:
	Shared.ask("payer", {"cost": cost}, func(ok: Variant) -> void:
		if not ok:
			Events.toast.emit("Trop tard, quelqu'un s'est servi avant toi", Color(1, 0.6, 0.45))
		if then.is_valid():
			then.call(ok == true))


## Range un objet qui sort de l'enclume.
func add_craft(it: Dictionary) -> void:
	discover_craft(it)
	Shared.ask("forge", {"it": it})


func shelve(it: Dictionary, slot: int, price: int, then := Callable()) -> void:
	Shared.ask("exposer", {"it": it, "slot": slot, "price": price}, then)


func unshelve(slot: int, then := Callable()) -> void:
	Shared.ask("deposer", {"slot": slot}, then)


func set_price(slot: int, price: int) -> void:
	Shared.ask("prix", {"slot": slot, "price": price})


func bag_count() -> int:
	var n := 0
	for k: String in bag:
		if Db.METALS.has(k):
			n += bag[k]
	return n


func bag_room(id: String, n := 1) -> bool:
	return not Db.METALS.has(id) or bag_count() + n <= int(stat("sac"))


## Ajoute au sac. Renvoie false si le minerai ne rentre plus.
func bag_add(id: String, n := 1) -> bool:
	if not bag_room(id, n):
		return false
	bag[id] = bag.get(id, 0) + n
	discover(id)
	Events.bag_changed.emit()
	return true


## Retire d'un de tes sacs, ou de la réserve commune. Pour un achat, préférer pay().
func take(store: Dictionary, id: String, n := 1) -> bool:
	if store.get(id, 0) < n:
		return false
	if is_same(store, stock):
		Shared.ask("stock", {"id": id, "n": -n})
		return true
	store[id] -= n
	if store[id] <= 0:
		store.erase(id)
	Events.bag_changed.emit()
	return true


func give(store: Dictionary, id: String, n := 1) -> void:
	discover(id)
	if is_same(store, stock):
		Shared.ask("stock", {"id": id, "n": n})
		return
	store[id] = store.get(id, 0) + n
	Events.bag_changed.emit()


## Range un objet forgé dans le coffre personnel, sans le compter comme une découverte.
func stash(k: String) -> void:
	chest[k] = chest.get(k, 0) + 1
	Events.bag_changed.emit()


func discover(id: String, v := 1) -> void:
	codex[id] = maxi(codex.get(id, 0), v)


func discover_craft(it: Dictionary) -> void:
	discover("%s/%s" % [it.recipe, it.metal], int(it.quality) + 1)


## Une sauvegarde d'avant le carnet connaît déjà ce qu'elle possède.
func _catch_up() -> void:
	for store: Dictionary in [stock, pouch]:
		for id: String in store:
			discover(id)
	for it: Variant in crafted + shelf:
		if it:
			discover_craft(it)


## Fin de descente. `keep` = part du sac conservée (1.0 si remonté vivant).
func bank_bag(keep := 1.0) -> Dictionary:
	var kept := {}
	for id: String in bag:
		var n := int(floorf(bag[id] * keep))
		if n > 0:
			kept[id] = n
			give(stock, id, n)
	bag.clear()
	Events.bag_changed.emit()
	return kept


func can_upgrade(id: String) -> bool:
	var up: Dictionary = Db.UPGRADES[id]
	var lvl: int = levels[id]
	if lvl >= up.costs.size():
		return false
	for k: String in up.costs[lvl]:
		if (money if k == "or" else stock.get(k, 0)) < up.costs[lvl][k]:
			return false
	return true


func upgrade(id: String) -> bool:
	if _paying or not can_upgrade(id):
		return false
	_paying = true
	pay(Db.UPGRADES[id].costs[levels[id]], func(ok: bool) -> void:
		_paying = false
		if ok:
			levels[id] += 1
			Events.upgraded.emit(id)
			save_game())
	return true


func buy(id: String) -> bool:
	var price: int = Db.ITEMS[id].price
	if money < price:
		return false
	pay({"or": price}, func(ok: bool) -> void:
		if ok:
			give(pouch, id))
	return true


# --- Sauvegarde -------------------------------------------------------------------------------------------------------

## Tout ce qui se sauvegarde, à plat (tests, anciennes sauvegardes).
const SAVED := ["money", "day", "stock", "pouch", "crafted", "shelf", "price_memory", "levels", "deepest", "bestiary", "codex", "seed_base", "seen_intro", "bag", "chest", "chantier"]


func has_save() -> bool:
	return world_id != "" and FileAccess.file_exists(Worlds.path(world_id))


func perso() -> Dictionary:
	var d := {}
	for k: String in PERSO:
		d[k] = get(k)
	return d


func _set_perso(d: Dictionary) -> void:
	for k: String in PERSO:
		var v: Variant = Shared._copy(d.get(k, PERSO[k]))
		if typeof(v) == typeof(PERSO[k]):
			set(k, v)
	# Une amélioration ajoutée depuis cette sauvegarde démarre au niveau 0.
	for k: String in PERSO.levels:
		levels[k] = clampi(int(levels.get(k, 0)), 0, Db.UPGRADES[k].values.size() - 1)
	_catch_up()
	Events.bag_changed.emit()


## Hôte et solo : tout le monde dans le fichier. Invité : ses affaires partent chez l'hôte.
func save_game() -> void:
	_auto = 0.0
	if Net.mode == Net.CLIENT:
		push_perso()
		return
	if not persist or world_id == "":
		return
	guests[Net.uid] = {"nom": Net.nick, "perso": perso()}
	Worlds.write(world_id, {"nom": world_name, "monde": Shared.to_save(), "joueurs": guests})


func open_world(id: String) -> bool:
	var d := Worlds.read(id)
	if d.is_empty():
		return false
	world_id = id
	world_name = d.nom
	guests = d.joueurs
	Shared.from_save(d.monde)
	_repair()
	_put_all_back()
	_set_perso(guests.get(Net.uid, {}).get("perso", {}))
	return true


func _fresh() -> void:
	Shared.reset()
	seed_base = randi() % 1000000
	if _rules():
		chantier = _rules().call("fresh")
		shelf = _rules().call("fresh_shelf")


func reset(title := "") -> void:
	_fresh()
	guests = {}
	world_id = Worlds.new_id()
	world_name = title if title else "La forge de %s" % Net.nick
	_set_perso({})
	save_game()


## Dernier monde joué sur cet ordinateur, ou une partie d'avant le multijoueur à convertir.
func back_home() -> void:
	var old := Worlds.old_save()
	if old and persist:
		world_id = Worlds.new_id()
		world_name = "La forge de Raty"
		guests = {}
		restore(old)
		save_game()
		return
	var all := Worlds.list()
	if all.is_empty() or not open_world(all[0].id):
		world_id = ""
		world_name = "La forge"
		_fresh()
		_set_perso({})


func restore(d: Dictionary) -> void:
	d = Worlds.ints(d)
	for k: String in SAVED:
		if d.has(k):
			set(k, d[k])
	_repair()
	_catch_up()


# --- Invités ----------------------------------------------------------------------------------------------------------

## Chez l'hôte : les affaires d'un joueur déjà venu, ou celles d'un débutant.
func perso_of(id: String) -> Dictionary:
	return guests.get(id, {}).get("perso", PERSO)


func keep_perso(id: String, who: String, d: Dictionary) -> void:
	guests[id] = {"nom": who, "perso": Worlds.ints(d)}


## Chez l'invité, à l'arrivée. L'état du monde est déjà dans Shared.
func join_world(mine: Dictionary, title: String) -> void:
	world_id = ""
	world_name = title
	guests = {}
	_set_perso(mine)
	_pushed = 0


func push_perso() -> void:
	var d := perso()
	var h := d.hash()
	if h != _pushed:
		_pushed = h
		Net.send_perso(d)
