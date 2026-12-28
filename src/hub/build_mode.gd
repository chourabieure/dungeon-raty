class_name BuildMode
extends Node3D
## Mode construction : un aperçu suit le regard, la case s'éclaire en vert ou en rouge, un clic pose.
## Outils : bâtir, déplacer, démonter, améliorer, paver. Aucune règle ici : tout est demandé à Chantier.

const REACH := 7.0
const OUI := Color(0.56, 0.86, 0.36, 0.42)
const NON := Color(0.95, 0.30, 0.20, 0.42)

var scene: ForgeScene
var tool := ""
var type := ""
var lvl := 1
var moving := 0
var rot := 0
var why := ""
var cell := Vector2i.ZERO
var target := {}
var _ghost: Furniture
var _ghost_key := ""
var _tile: MeshInstance3D
var _arrow: MeshInstance3D
var _mats := {}
var _card: BuildCard
var _hold := false
var _wait := false
var _was_tool := Player.Tool.PICK


func _ready() -> void:
	for k: Color in [OUI, NON]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = k
		m.disable_fog = true
		_mats[k] = m
	_tile = _quad(PlaneMesh.new(), Vector2.ONE)
	_arrow = _quad(PlaneMesh.new(), Vector2(0.5, 0.5))
	var pr := PrismMesh.new()
	pr.size = Vector3(0.7, 0.45, 0.02)
	_arrow.mesh = pr
	_arrow.rotation.x = PI * 0.5
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_card = BuildCard.new()
	_card.mode = self
	layer.add_child(_card)


func _quad(m: PlaneMesh, s: Vector2) -> MeshInstance3D:
	m.size = s
	var n := MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


func active() -> bool:
	return tool != ""


## t : bâtir (id = type), paver (id = niveau), déplacer (id = meuble, 0 = viser), démonter, monter.
func start(t: String, id: Variant = null) -> void:
	tool = t
	why = ""
	moving = 0
	_hold = true
	match t:
		"batir": type = id
		"paver": lvl = id
		"deplacer": _grab(int(id) if id else 0)
	_was_tool = scene.player.tool
	# L'arme ne frappe pas tant que le bouton est tenu : le marteau reste sage pendant qu'on vise.
	scene.player.tool = Player.Tool.WEAPON
	scene.player.hands.hammer = true
	# Face au joueur par défaut.
	rot = posmod(roundi(scene.player._yaw / (PI * 0.5)), 4)
	_update()


func _grab(id: int) -> void:
	moving = id
	if id:
		var b := Chantier.by_id(Game.chantier, id)
		type = b.type
		rot = b.rot


func stop() -> void:
	if not active():
		return
	tool = ""
	moving = 0
	scene.player.tool = _was_tool
	scene.player.hands.hammer = false
	_clear()
	_tile.visible = false
	_arrow.visible = false


func _clear() -> void:
	if _ghost:
		_ghost.queue_free()
	_ghost = null
	_ghost_key = ""


func _input(e: InputEvent) -> void:
	if not active() or scene.player.frozen:
		return
	if e.is_action_pressed("attack"):
		_hold = true
		_wait = false
		_apply()
	elif e.is_action_released("attack"):
		_hold = false
		return
	elif e.is_action_pressed("next_item") or e.is_action_pressed("swap"):
		rot = posmod(rot + 1, 4)
		Sfx.ui("clic", -10.0)
	elif e.is_action_pressed("block") or e.is_action_pressed("pause"):
		stop()
		Sfx.ui("clic", -10.0, 0.8)
	elif e.is_action_pressed("use_item"):
		stop()
		Events.open_menu.emit("chantier", {"scene": scene, "player": scene.player})
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_d: float) -> void:
	if not active():
		return
	if scene.shop.opened and tool != "paver":
		Events.toast.emit("Pas de travaux sur les meubles pendant l'ouverture", UiTheme.BAD)
		stop()
		return
	var old := cell
	_update()
	# Paver en tenant le bouton : on peint la route en marchant.
	if tool == "paver" and _hold and Input.is_action_pressed("attack") and cell != old and why == "":
		_apply()


func _update() -> void:
	var cam := scene.player.cam
	var from := cam.global_position
	var dir := scene.player.look_dir()
	var t := from.y / maxf(-dir.y, 0.02)
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var p := from + dir * t if t * Vector2(dir.x, dir.z).length() < REACH else from + flat * minf(REACH, 4.5)
	cell = Chantier.cell_at(p)
	var st: Dictionary = Game.chantier
	var w := world()
	target = Chantier.at(st, cell)
	if tool == "batir" or (tool == "deplacer" and moving):
		var size: Array = Db.BUILDS[type].taille
		if size[0] > 1:
			cell = Vector2i(roundi(p.x / Chantier.CELL - 0.5), roundi(p.z / Chantier.CELL - 0.5))
		why = Chantier.can_afford(w, type) if tool == "batir" else ""
		if why == "":
			why = Chantier.can_place(st, type, cell.x, cell.y, rot, moving)
		_show_ghost()
		_mark(Chantier.centre({"type": type, "x": cell.x, "z": cell.y}), Vector2(size[0], size[1]) * Chantier.CELL, true)
		return
	_clear()
	if tool == "paver":
		why = Chantier.can_pave(w, cell, lvl)
		_mark(Chantier.pos(cell), Vector2.ONE * Chantier.CELL, false)
		return
	if target.is_empty():
		why = "Vise un meuble"
		_mark(Chantier.pos(cell), Vector2.ONE * Chantier.CELL, false)
		return
	why = ""
	if tool == "demonter" and target.type in ["forge", "comptoir"]:
		why = "Impossible de s'en passer. Déplace-le plutôt"
	elif tool == "monter":
		var c: Array = Db.BUILDS[target.type].cout
		if target.lvl + 1 >= c.size():
			why = "Déjà au mieux"
		else:
			var m := Chantier.missing(w, c[target.lvl + 1])
			why = Chantier.why_missing(m) if m else ""
	var s: Array = Db.BUILDS[target.type].taille
	_mark(Chantier.centre(target), Vector2(s[0], s[1]) * Chantier.CELL, false)


static func world() -> Dictionary:
	return {"chantier": Game.chantier, "stock": Game.stock, "money": Game.money, "shelf": Game.shelf, "crafted": Game.crafted}


func _mark(p: Vector3, size: Vector2, arrow: bool) -> void:
	var m: Material = _mats[OUI if why == "" else NON]
	_tile.visible = true
	_tile.position = p + Vector3.UP * 0.06
	(_tile.mesh as PlaneMesh).size = size * 0.96
	_tile.material_override = m
	_arrow.visible = arrow
	_arrow.material_override = m
	_arrow.rotation = Vector3(PI * 0.5, rot * PI * 0.5, 0)
	_arrow.position = p + Vector3(sin(rot * PI * 0.5), 0, cos(rot * PI * 0.5)) * (size.y * 0.5 + 0.35) + Vector3.UP * 0.07


func _show_ghost() -> void:
	var k := "%s/%d" % [type, rot]
	var b := {"id": -1, "type": type, "x": cell.x, "z": cell.y, "rot": rot, "lvl": Chantier.by_id(Game.chantier, moving).get("lvl", 0)}
	if k != _ghost_key:
		_clear()
		_ghost_key = k
		_ghost = Furniture.make(b, scene, true)
		_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_ghost)
	_ghost.position = Chantier.centre(b)
	var m: Material = _mats[OUI if why == "" else NON]
	for n: MeshInstance3D in _ghost.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _refuse() -> void:
	Sfx.ui("tinte", -12.0, 0.6)
	_card.deny()


func _apply() -> void:
	_update()
	if tool == "deplacer" and not moving:
		if target.is_empty():
			_refuse()
		else:
			_grab(target.id)
			Sfx.ui("ramasse", -8.0)
		return
	if why:
		_refuse()
		return
	var a := {}
	match tool:
		"batir": a = {"do": "build", "type": type, "x": cell.x, "z": cell.y, "rot": rot}
		"deplacer": a = {"do": "move", "id": moving, "x": cell.x, "z": cell.y, "rot": rot}
		"demonter": a = {"do": "remove", "id": target.id}
		"monter": a = {"do": "raise", "id": target.id}
		"paver": a = {"do": "pave", "x": cell.x, "z": cell.y, "lvl": lvl}
	Game.chantier_do(a, _done.bind(a))


func _done(res: Variant, a: Dictionary) -> void:
	if not res is Dictionary or not res.get("ok", false):
		if res is Dictionary and res.get("why", ""):
			Events.toast.emit(res.why, UiTheme.BAD)
		_refuse()
		return
	var p := Chantier.pos(cell)
	Sfx.at("roche" if a.do == "pave" else "enclume", p, -5.0, 1.2 if a.do == "pave" else 0.8)
	Controls.rumble(0.3, 0.2, 0.08)
	Events.shake.emit(0.12)
	scene.player.hands.play("marteau", 0.34)
	if res.has("got"):
		ForgeScene.announce(res.got)
	if a.do == "move":
		_grab(0)
	elif a.do == "build" and Db.BUILDS[type].max <= Chantier.count(Game.chantier, type):
		stop()
