class_name Gisement
extends StaticBody3D
## Gisement de matériau : bois, argile, charbon, cristal… Quelques coups de pioche, ou la main pour les plus tendres.
## Comme les filons : l'hôte tient les points de vie (PlaceState), sync() est appelé chez tout le monde à chaque coup.

const SONS := {"souche": "impact", "champi_geant": "impact", "racines": "impact", "argile_banc": "pas", "carcasse": "mort_os", "cristal_grappe": "minerai", "geode": "minerai", "sel_cubes": "minerai", "gemmes": "minerai", "obsidienne_lames": "minerai"}
const LUEURS := {"resine_noeud": 0.7, "ruche": 0.6, "cristal_grappe": 1.1, "soufre_event": 0.7, "champi_geant": 0.5, "gemmes": 0.4}

var id := ""
## Gemme cachée d'un nid de gemmes, tirée par CaveLayout.
var gem := ""
var place := ""
var key := ""
var metal := ""
var data := {}
var _base: Node3D
var _shake := 0.0
var _local := false


func setup(n: Dictionary) -> void:
	id = n.id
	gem = n.get("gem", "")
	data = Db.GISEMENTS[id]
	position = n.pos
	collision_layer = 16
	collision_mask = 0
	var turn := float(hash(n.pos) % 628) * 0.01
	if data.on == "mur":
		var nrm: Vector3 = n.normal
		var side := nrm.cross(Vector3.UP).normalized()
		basis = Basis(side, nrm, side.cross(nrm))
		position -= nrm * 0.06
		# Un rayon de miel pend toujours vers le bas ; le reste se tourne comme il veut.
		if id != "ruche":
			basis = basis.rotated(nrm, turn)
	else:
		basis = Basis(Vector3.UP, turn)
		if data.on == "plafond":
			# Modelées base en bas : on les retourne, la tête en bas.
			basis = Basis(Vector3.RIGHT, PI) * basis
			position.y += 0.08
		else:
			position.y -= 0.04
	_base = Node3D.new()
	_base.scale = Vector3.ONE * (0.92 + 0.2 * float(hash(n.pos) % 100) * 0.01)
	add_child(_base)
	var m := Assets.node("gisements", "gangue" if id == "gemmes" else id, _base)
	var box := m.mesh.get_aabb()
	if id == "gemmes":
		var g := Assets.node("gisements", "gemmes", _base)
		Assets.tint(g, Db.ITEMS[gem].color)
		g.set_instance_shader_parameter("sheen", 0.35)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = box.size * Vector3(0.78, 0.92, 0.78)
	c.shape = s
	c.position = box.get_center()
	add_child(c)
	if data.hits == 0:
		Interactable.make(self, box.get_center(), box.size + Vector3.ONE * 0.35, "%s : %s" % ["Ouvrir" if id == "malle" else "Récolter", data.name.to_lower()], func(_p: Player) -> void: _strike(1.0))
	if LUEURS.has(id):
		var l := OmniLight3D.new()
		l.light_color = Db.ITEMS[gem].color if gem else data.color
		l.light_energy = LUEURS[id]
		l.omni_range = 3.6
		l.position = box.get_center() + Vector3.UP * 0.45
		add_child(l)
		LightBudget.register(l, false)
	set_process(false)


## Niveau de pioche nécessaire.
func needs() -> int:
	return data.pick


func full() -> float:
	return maxf(1.0, data.hits)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 5.0)
	_base.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.06 * _shake
	set_process(_shake > 0.0)


func mine(at: Vector3, dir: Vector3) -> bool:
	var pick := int(Game.stat("pioche"))
	_shake = 1.0
	set_process(true)
	if pick < needs():
		Fx.burst("etincelle", at, -dir, Color(1, 0.7, 0.3))
		Sfx.at("tinte", at, 0.0, 0.7)
		Events.toast.emit("%s : il faut une pioche niveau %d" % [data.name, needs()], Color(1, 0.6, 0.45))
		return false
	Fx.burst("roche", at, -dir, data.color.darkened(0.15))
	if LUEURS.has(id):
		Fx.burst("eclat", at, -dir, Db.ITEMS[gem].color if gem else data.color)
	Sfx.at(SONS.get(id, "roche"), at, -2.0, randf_range(0.9, 1.1))
	Events.noise_made.emit(at, 7.0)
	_strike(1.0 + 0.45 * (pick - needs()))
	return false


func blast() -> void:
	_strike(999.0)


func _strike(dmg: float) -> void:
	var out := global_basis.y
	var from := global_position + out * 0.4
	var loot := []
	for k: String in data.drop:
		for i in randi_range(data.drop[k][0], data.drop[k][1]):
			loot.append(PlaceState.loot_at(k, from, out))
	if gem:
		loot.append(PlaceState.loot_at(gem, from, out))
		if randf() < 0.3:
			loot.append(PlaceState.loot_at(gem, from, out))
	_local = true
	PlaceState.strike(place, key, full(), dmg, loot)


## L'hôte a compté un coup, le nôtre ou celui d'un autre.
func sync(left: float) -> void:
	if left > 0.0:
		_shake = 1.0
		set_process(true)
		_local = false
		return
	var mid := global_position + global_basis.y * 0.3
	Fx.burst("poussiere", mid, Vector3.UP, data.color.lerp(Color(0.55, 0.52, 0.5), 0.6))
	Fx.burst("roche", mid, Vector3.UP, data.color)
	Sfx.at("ramasse" if data.hits == 0 else "filon_casse", mid, -3.0)
	if _local and data.hits > 0:
		Events.shake.emit(0.18)
	queue_free()
