class_name BuildCard
extends Control
## Fiche du mode construction, en bas de l'écran : ce qu'on pose, son prix, pourquoi c'est refusé, les touches.
## Hors construction : un simple rappel de la touche du chantier.

const NAMES := {"deplacer": "Déplacer", "demonter": "Démonter", "monter": "Améliorer"}

var mode: BuildMode
var _no := 9.0


func _ready() -> void:
	theme = UiTheme.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func deny() -> void:
	_no = 0.0


func _process(delta: float) -> void:
	_no += delta
	queue_redraw()


func _hint(p: Vector2, glyph: String, text: String) -> float:
	var f := UiTheme.bold_font
	var w := UiTheme.key(self, p, glyph, 18) + 9.0
	draw_string_outline(f, p + Vector2(w, 0), text, UiTheme.LEFT, -1, 20, 6, Color(UiTheme.INK, 0.9))
	draw_string(f, p + Vector2(w, 0), text, UiTheme.LEFT, -1, 20, UiTheme.LIGHT)
	return w + f.get_string_size(text, UiTheme.LEFT, -1, 20).x + 26.0


func _draw() -> void:
	var pl := mode.scene.player
	if pl == null or not get_tree().get_nodes_in_group("menu_ouvert").is_empty():
		return
	if not mode.active():
		if not pl.frozen:
			_hint(Vector2(34, size.y - 36), Controls.glyph("use_item"), "Chantier")
		return
	var title: String
	var cost := {}
	var kicker := ""
	match mode.tool:
		"batir":
			title = Db.BUILDS[mode.type].name
			cost = Db.BUILDS[mode.type].cout[0]
			kicker = Db.BUILDS[mode.type].effets[0]
		"paver":
			title = Db.ROUTES[mode.lvl].name
			cost = Db.ROUTES[mode.lvl].cout
			kicker = "Tiens le bouton et marche pour tracer la route"
		_:
			title = NAMES[mode.tool]
			if mode.moving:
				title += " : " + Db.BUILDS[mode.type].name.to_lower()
			elif mode.target:
				var d: Dictionary = Db.BUILDS[mode.target.type]
				title += " : " + d.name.to_lower()
				if mode.tool == "monter" and mode.target.lvl + 1 < d.cout.size():
					cost = d.cout[mode.target.lvl + 1]
					kicker = d.effets[mini(mode.target.lvl + 1, d.effets.size() - 1)]
				elif mode.tool == "demonter":
					cost = Chantier.refund(mode.target)
					kicker = "Rend la moitié des matériaux" if cost else "Ne rend rien"
	var w := 620.0
	var r := Rect2(size.x * 0.5 - w * 0.5 + (sin(_no * 60.0) * 9.0 * exp(-_no * 9.0)), size.y - 226.0, w, 146.0)
	UiTheme.paper(self, r)
	UiTheme.write(self, UiTheme.title_font, r.position + Vector2(46, 56), title, 38, UiTheme.INK, UiTheme.LEFT, w - 68.0)
	UiTheme.write(self, UiTheme.hand_font, r.position + Vector2(46, 84), mode.why if mode.why else kicker, 24, UiTheme.RUST if mode.why else UiTheme.DIM, UiTheme.LEFT, w - 68.0)
	var x := r.position.x + 46.0
	for k: String in cost:
		var have: int = Game.money if k == "or" else Game.stock.get(k, 0)
		var plus := mode.tool == "demonter"
		UiTheme.stick(self, "piece" if k == "or" else k, Vector2(x + 16, r.position.y + 110), 40.0)
		var s := "+%d" % cost[k] if plus else "%d / %d" % [mini(have, 999), cost[k]]
		draw_string(UiTheme.bold_font, Vector2(x + 40, r.position.y + 117), s, UiTheme.LEFT, -1, 19, UiTheme.MOSS if plus or have >= cost[k] else UiTheme.RUST)
		x += 58.0 + UiTheme.bold_font.get_string_size(s, UiTheme.LEFT, -1, 19).x
	var p := Vector2(r.position.x + 20, size.y - 40)
	p.x += _hint(p, Controls.glyph("attack"), "Poser" if mode.tool in ["batir", "paver"] or mode.moving else "Choisir")
	if mode.tool == "batir" or mode.moving:
		p.x += _hint(p, Controls.glyph("next_item"), "Tourner")
	p.x += _hint(p, Controls.glyph("use_item"), "Plans")
	_hint(p, Controls.glyph("block"), "Finir")
