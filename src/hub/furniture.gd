class_name Furniture
extends Node3D
## Un meuble de l'atelier : modèles, collisions, lampes et interactions d'après son entrée dans le chantier.
## Origine au centre de l'emprise, avant vers +Z. `ghost` : aperçu sans collision ni interaction.

## Forge : positions de l'ancienne maison, où le fourneau était en (-3.2, 0.06, -3.35). ForgeGame les relit telles quelles.
const FORGE_ORIGINE := Vector3(-3.35, 0.0, -2.05)
const COIN := Vector3(-0.72, 0, -0.72)

var data := {}
var scene: ForgeScene
var ghost := false
var fire: Flicker
var _shown: Array = []


static func make(b: Dictionary, s: ForgeScene, as_ghost := false) -> Furniture:
	var f := Furniture.new()
	f.data = b.duplicate()
	f.scene = s
	f.ghost = as_ghost
	f.position = Chantier.centre(b)
	f.rotation.y = b.rot * PI * 0.5
	return f


func _ready() -> void:
	match data.type:
		"forge": _forge()
		"etabli":
			_put("forge", "etabli", Vector3(0, 0, -0.35))
			_part("gobelin", "marteau", Vector3(0.35, 0.80, -0.25), 0.8).rotation_degrees = Vector3(90, 40, 0)
			_part("forge", "lingot", Vector3(-0.45, 0.78, -0.4), 0.5)
		"coffre":
			_put("forge", "coffre", Vector3(0, 0, -0.4))
			_put("forge", "caisse", Vector3(0.70, 0, -0.55), 0.2, 0.8)
			_part("decor", "corde_lovee", Vector3(0.62, 0.40, -0.6), 0.6, 0.7)
			_part("decor", "outils", Vector3(-0.05, 0, 0.45), 0.4, 0.7)
		"perso":
			_put("forge", "coffre", Vector3(0, 0, -0.4), 0.0, 0.85)
			_part("gisements", "toile", Vector3(0.05, 0.62, -0.4), 0.3)
		"feu":
			_put("grotte", "foyer", Vector3.ZERO)
			for i in 3:
				var a := 0.5 + i * 2.2
				_part("decor", "tabouret", Vector3(sin(a), 0, cos(a)) * 0.82, a + 0.3)
			_flames(Vector3(0, 0.06, 0), 0.28, 2.6, 10.0)
		"comptoir":
			if data.lvl > 0:
				_put("forge", "comptoir", Vector3(0, 0, 0.1), 0.0, 0.86)
			else:
				_put("atelier", "comptoir_fortune", Vector3(0, 0, 0.1))
			var top := 0.80 if data.lvl > 0 else 0.86
			_part("decor", "bougies", Vector3(-0.72, top, 0.05), 0.4)
			_part("decor", "vaisselle", Vector3(0.62, top, 0.0), 0.8, 0.8)
			_part("decor", "sacs", Vector3(-0.35, 0, -0.68), PI, 0.75)
			_glow(Vector3(-0.72, top + 0.35, 0.1), 0.9, 3.5)
		"tonneau":
			_put("forge", "tonneau", Vector3(-0.55, 0, -0.55), 0.6)
			_put("forge", "caisse", Vector3(0.15, 0, -0.66), 0.15, 0.85)
		"lampadaire":
			_put("atelier", "lampadaire", COIN, -PI * 0.25)
			_glow(COIN + Vector3(0.24, 1.7, 0.24), 1.5, 6.5)
		"grande_enseigne": _put("atelier", "grande_enseigne", Vector3(-0.1, 0, -0.75))
		"banc": _put("atelier", "banc", Vector3(0, 0, -0.68))
		"pot_champi":
			_put("atelier", "pot_champi", Vector3(-0.62, 0, -0.62))
			_soft(Vector3(-0.5, 0.9, -0.5), Color(1.0, 0.86, 0.55), 0.6, 3.0)
		"tapis": _part("atelier", "tapis", Vector3(0, 0.03, 0))
		"tente": _put("atelier", "tente", Vector3.ZERO)
		"etal", "vitrine":
			_put("atelier", data.type, Vector3(0, 0, -0.1))
		"provisions": _put("atelier", "provisions", Vector3(0, 0, -0.6))
		"four_briques":
			_put("atelier", "four_briques", Vector3(-0.1, 0, -0.15))
			_flames(Vector3(-0.1, 0.30, 0.05), 0.12, 1.2, 4.5)
		"cuisine":
			_put("atelier", "cuisine", Vector3(0, 0, -0.45))
			_soft(Vector3(-0.42, 1.2, -0.1), Color(1.0, 0.78, 0.5), 0.8, 3.0)
		"metier": _put("atelier", "metier", Vector3(0, 0, -0.45))
		_: _put("atelier", data.type, Vector3(0, 0, -0.25))
	if ghost:
		return
	_interactions()
	refresh_shelf()


func _part(kit: String, part: String, pos: Vector3, yaw := 0.0, k := 1.0) -> MeshInstance3D:
	var m := Assets.node(kit, part, self, pos, yaw)
	m.scale = Vector3.ONE * k
	return m


## Pièce pleine : le modèle et sa boîte de collision.
func _put(kit: String, part: String, pos: Vector3, yaw := 0.0, k := 1.0) -> MeshInstance3D:
	var m := _part(kit, part, pos, yaw, k)
	if not ghost:
		var box := m.mesh.get_aabb()
		if part in ["lampadaire", "grande_enseigne"]:
			box = AABB(Vector3(-0.82 if part == "grande_enseigne" else -0.12, 0, -0.12), Vector3(0.24, 2.0, 0.24))
		ForgeScene.solid(m, box)
	return m


func _flames(pos: Vector3, size: float, energy: float, reach: float) -> void:
	var f := Camp.flames(size)
	f.position = pos
	add_child(f)
	if not ghost:
		fire = Flicker.make(self, pos + Vector3(0, 0.7, 0.15), Color(1.0, 0.76, 0.50), energy, reach, 1.0)


func _glow(pos: Vector3, energy: float, reach: float) -> void:
	if not ghost:
		Flicker.make(self, pos, Color(1.0, 0.84, 0.62), energy, reach, 0.9).set_meta("s", false)


func _soft(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	if ghost:
		return
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	LightBudget.register(l, false)


# --- Forge ------------------------------------------------------------------------------------------------------------

## Convertit un point de l'ancienne maison en point local de la forge.
static func forge_local(p: Vector3) -> Vector3:
	return p - FORGE_ORIGINE


func _forge() -> void:
	var body: String = ["foyer_fortune", "fourneau", "haut_fourneau"][data.lvl]
	var foot := forge_local(Vector3(-3.2, 0, -3.35))
	_put("forge" if data.lvl == 1 else "atelier", body, foot)
	_put("forge", "soufflet", forge_local(Vector3(-4.62, 0, -2.95)), PI * 0.5, 0.9)
	_put("forge", "enclume", forge_local(Vector3(-2.2, 0, -0.9)), PI * 0.5)
	_put("forge", "baquet", forge_local(Vector3(-3.9, 0, -0.9)))
	_part("gisements", "charbon", forge_local(Vector3(-1.95, 0, -3.3)), 0.4, 2.6)
	var hot := forge_local(Vector3(-3.2, 0.74, -2.95))
	var f := Camp.flames(0.22 if data.lvl else 0.30)
	f.position = hot
	add_child(f)
	if not ghost:
		fire = Flicker.make(self, hot + Vector3(0, 0.4, 0.6), Color(1.0, 0.72, 0.45), 1.9, 7.0, 1.0)


# --- Interactions -----------------------------------------------------------------------------------------------------

func _interactions() -> void:
	var d: Dictionary = Db.BUILDS[data.type]
	if data.type == "forge":
		_act(forge_local(Vector3(-3.2, 0.95, -2.7)), Vector3(1.3, 1.1, 0.9), "Forger", "recettes")
	elif data.type == "comptoir":
		Interactable.make(self, Vector3(0, 1.0, 0.1), Vector3(1.9, 1.1, 1.0), scene.shop.till_prompt, scene.shop.till)
	elif d.has("places"):
		for i in int(d.places):
			Interactable.make(self, slot_pos(i) + Vector3.UP * 0.15, Vector3(0.8, 0.8, 0.8), _slot_prompt.bind(i), func(p: Player) -> void:
				Events.open_menu.emit("vitrine", {"slot": int(data.slot) + i, "scene": scene, "player": p}))
	elif data.type == "tente":
		Interactable.make(self, Vector3(0, 0.6, 0.3), Vector3(1.4, 1.2, 1.6), scene.sleep_prompt, scene.sleep)
	elif d.has("menu"):
		var text: String = {"ameliorations": "Établi : améliorer l'équipement", "sac": "Réserve et carnet", "coffre": "Coffre personnel", "marchand": "Acheter des provisions", "cuisine": "Cuisiner", "sertir": "Sertir une gemme"}.get(d.menu, d.name)
		_act(Vector3(0, 0.9, -0.2), Vector3(1.7, 1.4, 1.1), text, d.menu)


func _act(pos: Vector3, size: Vector3, text: String, menu: String) -> void:
	Interactable.make(self, pos, size, text, func(p: Player) -> void: Events.open_menu.emit(menu, {"scene": scene, "player": p, "poste": data.type}))


# --- Vitrine ----------------------------------------------------------------------------------------------------------

static func slot_pos(i: int) -> Vector3:
	return Vector3(-0.42 + 0.84 * i, 0.90, -0.1)


func _slot_prompt(i: int) -> String:
	var it: Variant = Game.shelf[data.slot + i] if data.slot + i < Game.shelf.size() else null
	if it:
		return "%s : %d or" % [Db.craft_name(it), it.price]
	return "Mettre en vitrine" if not Game.crafted.is_empty() else "Place libre"


func refresh_shelf() -> void:
	for n: Node in _shown:
		n.queue_free()
	_shown.clear()
	if ghost or not data.has("slot"):
		return
	for i in int(Db.BUILDS[data.type].places):
		var it: Variant = Game.shelf[data.slot + i] if data.slot + i < Game.shelf.size() else null
		if not it:
			continue
		var pivot := Node3D.new()
		pivot.position = slot_pos(i)
		add_child(pivot)
		var m := Assets.craft(it, pivot)
		_pose(m, it.recipe)
		if it.get("gem", ""):
			var g := Assets.node("gisements", "gemme", pivot, Vector3(0, 0.16, 0.10))
			g.scale = Vector3.ONE * 0.55
			Assets.tint(g, Db.ITEMS[it.gem].color)
			g.set_instance_shader_parameter("sheen", 0.4)
		_shown.append(pivot)


## Présentation de chaque type d'objet sur le drap de l'étal.
static func _pose(m: Node3D, recipe: String) -> void:
	match recipe:
		"epee", "dague":
			m.rotation_degrees = Vector3(-90, 0, 0)
			m.position = Vector3(0, 0.0, 0.18 if recipe == "epee" else 0.05)
			m.scale = Vector3.ONE * 0.85
		"hache":
			m.rotation_degrees = Vector3(-78, 0, 90)
			m.scale = Vector3.ONE * 0.85
		"bouclier":
			m.rotation_degrees = Vector3(-20, 0, 0)
			m.position.y = 0.26
			m.scale = Vector3.ONE * 0.9
