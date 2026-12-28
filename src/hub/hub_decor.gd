class_name HubDecor
extends Node3D
## Habillage automatique de l'atelier, déduit de l'état : sols des routes, étais de galerie, traces de veines sur les parois,
## débouchés vers la surface, cailloux et champignons au pied des murs. Rien ici n'est sauvegardé ni bloquant.

## Trace d'une poche sur la paroi : [kit, pièce, échelle, pièce teintée].
const TRACES := {
	"argile": ["gisements", "argile_banc", 0.62], "charbon": ["gisements", "charbon_veine", 0.85], "quartz": ["gisements", "geode", 0.85], "sel": ["gisements", "sel_cubes", 0.8], "bois": ["gisements", "resine_noeud", 0.9],
	"cristal": ["gisements", "cristal_grappe", 0.6], "bronze": ["grotte", "filon", 0.8, "pepites"], "fer": ["grotte", "filon", 0.8, "pepites"], "argent": ["grotte", "filon", 0.8, "pepites"], "mithril": ["grotte", "filon", 0.8, "pepites"],
	"emeraude": ["gisements", "gangue", 0.9, "gemmes"], "saphir": ["gisements", "gangue", 0.9, "gemmes"], "rubis": ["gisements", "gangue", 0.9, "gemmes"], "diamant": ["gisements", "gangue", 0.9, "gemmes"],
}

var scene: ForgeScene
var rock: HubRock
var _auto: Node3D
var _hash := 0


func _ready() -> void:
	_surface()
	refresh()


func refresh() -> void:
	var st: Dictionary = Game.chantier
	var h := hash([st.dug, st.floors, st.built.map(func(b: Dictionary) -> Array: return [b.type, b.x, b.z, b.rot])])
	if h == _hash:
		return
	_hash = h
	if _auto:
		_auto.queue_free()
	_auto = Node3D.new()
	add_child(_auto)
	_floors(st)
	_struts(st)
	_veins(st)
	_litter(st)
	_props(st)
	_ground(st)
	_lamps(st)


func _many(kit: String, part: String, list: Array, reach := 40.0) -> void:
	if list.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Assets.mesh(kit, part)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = reach
	_auto.add_child(n)


static func _roll(c: Vector2i, salt: int) -> float:
	return float(absi(hash([c.x, c.y, salt])) % 1000) / 1000.0


func _floors(st: Dictionary) -> void:
	var lists := {}
	for k: String in st.floors:
		var c := Chantier.cell(k)
		var lvl := int(st.floors[k])
		if not lists.has(lvl):
			lists[lvl] = []
		lists[lvl].append(Transform3D(Basis(Vector3.UP, PI * 0.5 * int(_roll(c, 1) * 4.0)), Chantier.pos(c)))
	for lvl: int in lists:
		_many("atelier", "route_%d" % lvl, lists[lvl], 60.0)


## Un étai toutes les deux cases dans les galeries droites, jamais dans une salle ni sur un meuble.
func _struts(st: Dictionary) -> void:
	var list := []
	for z in range(Chantier.Z0, -Chantier.Z0 + 1):
		for x in range(Chantier.X0, -Chantier.X0 + 1):
			var c := Vector2i(x, z)
			if not Chantier.is_open(st, c) or Chantier.height(c) > 3.1 or Chantier.at(st, c):
				continue
			var e := Chantier.is_open(st, c + Vector2i(1, 0))
			var w := Chantier.is_open(st, c + Vector2i(-1, 0))
			var n := Chantier.is_open(st, c + Vector2i(0, -1))
			var s := Chantier.is_open(st, c + Vector2i(0, 1))
			if n and s and not e and not w and posmod(z, 2) == 0:
				list.append(Transform3D(Basis.IDENTITY, Chantier.pos(c)))
			elif e and w and not n and not s and posmod(x, 2) == 0:
				list.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Chantier.pos(c)))
	_many("grotte", "etai", list)


## Ce que la roche cache affleure sur la paroi : on sait où ça vaut le coup de creuser.
func _veins(st: Dictionary) -> void:
	for z in range(Chantier.Z0, -Chantier.Z0 + 1):
		for x in range(Chantier.X0, -Chantier.X0 + 1):
			var c := Vector2i(x, z)
			if Chantier.is_open(st, c) or Chantier.edge(c):
				continue
			var p := Chantier.pocket(c)
			if p.is_empty():
				continue
			for d in Chantier.VOISINS:
				if not Chantier.is_open(st, c + d):
					continue
				var hit := rock.march(Chantier.pos(c + d) + Vector3(0, 0.9 + 0.5 * _roll(c, 3), 0), Vector3(-d.x, 0, -d.y), 2.2)
				if hit.is_empty():
					continue
				var t: Array = TRACES[p.id]
				var nrm: Vector3 = hit.normal
				var side := nrm.cross(Vector3.UP).normalized()
				var piv := Node3D.new()
				piv.basis = Basis(side, nrm, side.cross(nrm)).scaled(Vector3.ONE * t[2])
				piv.position = hit.pos - nrm * 0.10
				_auto.add_child(piv)
				Assets.node(t[0], t[1], piv)
				if t.size() > 3:
					var g := Assets.node(t[0], t[3], piv)
					var col: Color = Db.METALS[p.id].color if Db.METALS.has(p.id) else Db.ITEMS[p.id].color
					Assets.tint(g, col)
					g.set_instance_shader_parameter("sheen", 0.25)


## Cailloux, fougères et champignons : contre les murs, jamais dans le passage, sur un meuble ou sur une route.
func _litter(st: Dictionary) -> void:
	var lists := {"caillou_a": [], "caillou_b": [], "champi_a": [], "fougere": [], "stalactite": [], "racines": []}
	for z in range(Chantier.Z0, -Chantier.Z0 + 1):
		for x in range(Chantier.X0, -Chantier.X0 + 1):
			var c := Vector2i(x, z)
			if not Chantier.is_open(st, c) or Chantier.plan(c) == "~":
				continue
			var wild := Chantier.plan(c) != "#"
			if Chantier.height(c) > 4.0 and _roll(c, 9) < 0.55:
				var up := rock.march(Chantier.pos(c) + Vector3(_roll(c, 10) - 0.5, 2.0, _roll(c, 11) - 0.5), Vector3.UP)
				if up:
					lists["stalactite" if _roll(c, 13) < 0.6 else "racines"].append(Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * (0.7 + _roll(c, 12))), up.pos + Vector3.UP * 0.08))
			if Chantier.at(st, c) or st.floors.has(Chantier.key(c)):
				continue
			for i in 4:
				var d := Chantier.VOISINS[i]
				if Chantier.is_open(st, c + d) or _roll(c, 20 + i) > (0.75 if wild else 0.4):
					continue
				var along := Vector3(d.y, 0, d.x) * (_roll(c, 30 + i) - 0.5) * 1.5
				var hit := rock.march(Chantier.pos(c) + along * 0.6 + Vector3.UP * 0.25, Vector3(d.x, 0, d.y), 2.0)
				if hit.is_empty():
					continue
				var p: Vector3 = hit.pos - Vector3(d.x, 0, d.y) * (0.12 + 0.12 * _roll(c, 40 + i))
				p.y = -0.02
				var kind: String = ["caillou_a", "caillou_b", "caillou_a", "champi_a", "fougere"][int(_roll(c, 50 + i) * (5.0 if wild else 2.99))]
				lists[kind].append(Transform3D(Basis(Vector3.UP, _roll(c, 60 + i) * TAU).scaled(Vector3.ONE * (0.6 + 0.6 * _roll(c, 70 + i))), p))
	for k: String in lists:
		_many("gisements" if k == "racines" else "grotte", k, lists[k], 26.0)


## Pièce adossée au mur de la case `c`, côté `d`. `off` : décalage le long du mur. Renvoie le nœud, ou null si le mur est trop loin.
func _against(c: Vector2i, d: Vector2i, off: float, kit: String, part: String, k: float, turn: float) -> Node3D:
	var out := Vector3(d.x, 0, d.y)
	var side := Vector3(-d.y, 0, d.x)
	var hit := rock.march(Chantier.pos(c) + side * off + Vector3.UP * 0.35, out, 2.2)
	if hit.is_empty():
		return null
	var m := Assets.node(kit, part, _auto)
	var box := m.mesh.get_aabb()
	var half := maxf(box.size.x, box.size.z) * 0.5 * k
	m.position = Vector3(hit.pos.x, 0.0, hit.pos.z) - out * (half * 0.92 + 0.05)
	m.rotation.y = atan2(-out.x, -out.z) + turn
	m.scale = Vector3.ONE * k
	if part == "echelle":
		# Appuyée : le pied avance, la tête touche la paroi.
		m.position -= out * 0.42
		m.rotation.x = -0.20
	elif box.size.y * k > 0.45:
		ForgeScene.solid(m, box)
	return m


## Ce qui s'entasse contre les murs libres des salles : chaque poste a son désordre, le reste est du stockage.
const VRAC := {
	"scierie": [["atelier", "tas_bois", 1.0], ["decor", "planches", 0.9], ["decor", "outils", 1.0]], "taille": [["atelier", "tas_pierre", 1.0], ["decor", "brouette", 0.9], ["decor", "outils", 1.0]], "four_briques": [["atelier", "pile_briques", 1.2], ["decor", "sacs", 0.95]],
	"forge": [["atelier", "tas_bois", 0.95], ["decor", "outils", 1.0], ["forge", "tonneau", 0.9], ["decor", "seau", 1.0]], "metier": [["decor", "sacs", 1.0], ["decor", "corde_lovee", 1.0]], "cuisine": [["forge", "tonneau", 0.95], ["decor", "sacs", 1.0], ["decor", "seau", 1.0]],
	"comptoir": [["forge", "caisse", 1.0], ["decor", "sacs", 1.0]], "tente": [["decor", "seau", 1.0], ["forge", "caisse", 0.8]], "verrerie": [["decor", "caisse_eventree", 1.0], ["decor", "seau", 1.0]],
	"": [["forge", "caisse", 0.95], ["forge", "tonneau", 0.95], ["decor", "sacs", 1.0], ["decor", "echelle", 0.95], ["decor", "corde_lovee", 1.0], ["decor", "tas_minerai", 0.9], ["decor", "wagonnet", 0.85], ["decor", "tonneau_couche", 0.95]],
}


func _props(st: Dictionary) -> void:
	var torches: Array[Vector2i] = []
	for z in range(Chantier.Z0, -Chantier.Z0 + 1):
		for x in range(Chantier.X0, -Chantier.X0 + 1):
			var c := Vector2i(x, z)
			if not Chantier.is_open(st, c) or Chantier.reserved(c) or Chantier.plan(c) == "*":
				continue
			var walls: Array[Vector2i] = []
			for d in Chantier.VOISINS:
				if not Chantier.is_open(st, c + d):
					walls.append(d)
			# Un passage étroit reste dégagé.
			var strait := walls.size() == 2 and walls[0] == -walls[1]
			if walls.is_empty() or walls.size() > 2 or strait:
				continue
			var d := walls[int(_roll(c, 80) * walls.size())]
			var used := Chantier.at(st, c)
			# Une torche par pan de mur, là où quelqu'un travaille ou passe.
			if (used.is_empty() or Db.BUILDS[used.type].get("passe", false)) and _roll(c, 81) < 0.85 and torches.all(func(o: Vector2i) -> bool: return maxi(absi(o.x - c.x), absi(o.y - c.y)) >= 4):
				if _torch(c, d):
					torches.append(c)
			elif Chantier.height(c) > 4.0 and _roll(c, 90) < 0.4:
				var wall := rock.march(Chantier.pos(c) + Vector3.UP * 2.2, Vector3(d.x, 0, d.y), 2.2)
				if wall:
					Assets.node("decor", "banniere", _auto, wall.pos - Vector3(d.x, 0, d.y) * 0.16 + Vector3.UP * 0.35, atan2(d.x, d.y))
			if used or st.floors.has(Chantier.key(c)):
				continue
			var near := ""
			var best := 3.2
			for b: Dictionary in st.built:
				var far := Chantier.centre(b).distance_to(Chantier.pos(c)) / Chantier.CELL
				if VRAC.has(b.type) and far < best:
					best = far
					near = b.type
			if _roll(c, 82) > (0.9 if near else 0.6):
				continue
			var set_: Array = VRAC[near]
			var off := (_roll(c, 83) - 0.5) * 0.7
			var a: Array = set_[int(_roll(c, 84) * set_.size())]
			_against(c, d, off, a[0], a[1], a[2] * (0.92 + 0.16 * _roll(c, 85)), (_roll(c, 86) - 0.5) * 0.5)
			if _roll(c, 87) < 0.5 and walls.size() == 1:
				var e: Array = set_[int(_roll(c, 88) * set_.size())]
				if e != a:
					_against(c, d, off + (0.85 if off < 0.0 else -0.85), e[0], e[1], e[2] * 0.85, _roll(c, 89) * 1.2)


## Sol des salles : mousse, gravats, éclats de bois, de plus en plus rares vers les postes de travail. Rien ne dépasse la cheville.
func _ground(st: Dictionary) -> void:
	var lists := {"mousse": [], "planches": [], "eclats": [], "gravats": []}
	for z in range(Chantier.Z0, -Chantier.Z0 + 1):
		for x in range(Chantier.X0, -Chantier.X0 + 1):
			var c := Vector2i(x, z)
			if not Chantier.is_open(st, c) or Chantier.reserved(c) or Chantier.at(st, c) or st.floors.has(Chantier.key(c)):
				continue
			for i in 4:
				var p := Chantier.pos(c) + Vector3(_roll(c, 100 + i) - 0.5, 0, _roll(c, 110 + i) - 0.5) * 1.8
				# Contre la paroi l'objet entrerait dans la roche.
				if rock.sample(p + Vector3.UP * 0.4) > -0.35:
					continue
				var r := _roll(c, 120 + i)
				var kind: String = "mousse" if r < 0.24 else ("gravats" if r < 0.78 else ("eclats" if r < 0.93 else "planches"))
				if kind == "planches" and (i or _roll(c, 140) > 0.4):
					continue
				var k: float = {"mousse": 1.0, "planches": 0.55, "eclats": 0.5, "gravats": 0.42}[kind] * (0.7 + 0.6 * _roll(c, 130 + i))
				lists[kind].append(Transform3D(Basis(Vector3.UP, r * 40.0).scaled(Vector3.ONE * k), p + Vector3.DOWN * 0.01))
	_many("decor", "mousse", lists.mousse, 22.0)
	_many("decor", "planches", lists.planches, 22.0)
	_many("gisements", "bois", lists.eclats, 16.0)
	_many("grotte", "caillou_b", lists.gravats, 16.0)


## Lanternes pendues à la voûte des grandes salles, au-dessus des têtes.
func _lamps(st: Dictionary) -> void:
	var hung: Array[Vector2i] = []
	for z in range(Chantier.Z0, -Chantier.Z0 + 1):
		for x in range(Chantier.X0, -Chantier.X0 + 1):
			var c := Vector2i(x, z)
			if Chantier.plan(c) != "o" or _roll(c, 150) > 0.5 or Chantier.VOISINS.any(func(d: Vector2i) -> bool: return not Chantier.is_open(st, c + d)):
				continue
			if hung.any(func(o: Vector2i) -> bool: return maxi(absi(o.x - c.x), absi(o.y - c.y)) < 4):
				continue
			var p := Chantier.pos(c) + Vector3(_roll(c, 151) - 0.5, 0, _roll(c, 152) - 0.5) * 0.8
			var top := rock.march(p + Vector3.UP * 2.0, Vector3.UP)
			if top.is_empty():
				continue
			hung.append(c)
			var y := 2.55 + 0.35 * _roll(c, 153)
			var cord := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.025, top.pos.y - y + 0.15, 0.025)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.20, 0.13, 0.10)
			mat.roughness = 1.0
			b.material = mat
			cord.mesh = b
			cord.position = Vector3(p.x, y + b.size.y * 0.5, p.z)
			cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_auto.add_child(cord)
			Assets.node("decor", "lanterne_susp", _auto, Vector3(p.x, y, p.z), _roll(c, 154) * TAU)
			Flicker.make(_auto, Vector3(p.x, y - 0.62, p.z), Color(1.0, 0.80, 0.54), 1.5, 7.5, 1.0).set_meta("s", false)


func _torch(c: Vector2i, d: Vector2i) -> bool:
	var out := Vector3(d.x, 0, d.y)
	var hit := rock.march(Chantier.pos(c) + Vector3.UP * 1.65, out, 2.2)
	if hit.is_empty():
		return false
	var m := Assets.node("grotte", "torche", _auto, hit.pos - out * 0.06 + Vector3.DOWN * 0.25)
	m.basis = Basis(out.cross(Vector3.UP).normalized(), 0.42) * Basis.IDENTITY.scaled(Vector3.ONE * 1.15)
	var tip := m.position + m.basis.y * 0.42
	var f := Camp.flames(0.13)
	f.position = tip
	_auto.add_child(f)
	Flicker.make(_auto, tip - out * 0.35 + Vector3.UP * 0.1, Color(1.0, 0.74, 0.46), 1.35, 6.5, 1.0).set_meta("s", false)
	return true


## Les trois débouchés et la descente : fixes, posés une fois.
func _surface() -> void:
	var e := Chantier.pos(Chantier.entry_cell("est"))
	Assets.node("atelier", "porche", self, e + Vector3(-0.7, 0, 0), PI * 0.5)
	_daylight(e + Vector3(1.05, 1.5, 0), -PI * 0.5, Vector2(2.6, 3.4), Vector3(-5, -1.2, 0))
	var n := Chantier.pos(Chantier.entry_cell("nord"))
	Assets.node("atelier", "marches", self, n + Vector3(0, 0, -0.35))
	Assets.node("atelier", "porche", self, n + Vector3(0, 0, 0.75))
	_daylight(n + Vector3(0, 2.2, -1.0), 0.0, Vector2(2.8, 3.0), Vector3(0, -1.6, 4))
	var s := Chantier.pos(Chantier.entry_cell("sud"))
	Assets.node("atelier", "barque", self, s + Vector3(2.3, -0.30, 1.75), 1.45)
	var water := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(17.0, 6.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/hub/eau.gdshader")
	q.material = mat
	water.mesh = q
	water.position = s + Vector3(6.0, -0.16, 3.4)
	add_child(water)
	for i in 4:
		_wall_glow([Vector2i(-10, -8), Vector2i(8, -7), Vector2i(-12, 6), Vector2i(11, 8)][i])


func _wall_glow(c: Vector2i) -> void:
	var l := OmniLight3D.new()
	l.position = Chantier.pos(c) + Vector3(0, 1.2, 0)
	l.light_color = Color(0.72, 0.86, 0.66)
	l.light_energy = 1.1
	l.omni_range = 5.0
	add_child(l)
	LightBudget.register(l, false)
	for i in 6:
		Assets.node("grotte", "champi_b", self, Chantier.pos(c) + Vector3(cos(i * 1.7) * 0.7, 0, sin(i * 1.7) * 0.7), i * 1.3).scale = Vector3.ONE * (0.7 + 0.15 * (i % 4))


## Le dehors : un aplat de jour et son rayon dans la poussière.
func _daylight(p: Vector3, yaw: float, size: Vector2, aim: Vector3) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.93, 0.93, 0.84)
	q.material = mat
	m.mesh = q
	m.position = p
	m.rotation.y = yaw
	add_child(m)
	var s := SpotLight3D.new()
	s.light_color = Color(1.0, 0.97, 0.88)
	s.light_energy = 4.0
	s.light_volumetric_fog_energy = 5.0
	s.spot_range = 11.0
	s.spot_angle = 38.0
	s.spot_attenuation = 0.6
	add_child(s)
	s.look_at_from_position(p + Vector3.UP * 0.6, p + aim)
	LightBudget.register(s)
