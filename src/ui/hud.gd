class_name Hud
extends Control
## Affichage tête haute, dessiné en un seul _draw avec les pièces du carnet (UiTheme). Aucun nœud créé par notification.

const TOASTS := 5

var player: Player
var craft: ForgeGame
var show_all := true

var _toasts := []
var _dmg := []
var _prompt := ""
var _hurt := 0.0
var _hurt_dir := 0.0
var _confirm := 0.0
var _strong := false
var _title := ""
var _sub := ""
var _title_t := 0.0
var _hp_lag := 1.0
var _money := 0.0
var _time := 0.0
## Petits sursauts : argent gagné, sac modifié, objet rapide changé.
var _coin := 0.0
var _bagged := 0.0
var _swapped := 0.0
var _quick := ""
var _bag_n := 0
var _shown := {}
var _shown_t := 0.0
var _vignette: GradientTexture2D


func _ready() -> void:
	theme = UiTheme.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_money = Game.money
	_vignette = GradientTexture2D.new()
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.05, 0.9)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_offset(0, 0.45)
	g.set_color(1, Color(1, 1, 1, 1))
	_vignette.gradient = g
	add_to_group("titreur")
	Events.toast.connect(func(t: String, c: Color) -> void:
		if not _toasts.is_empty() and _toasts[-1].text == t and _toasts[-1].t > 2.0:
			_toasts[-1].n += 1
			_toasts[-1].t = 3.2
			return
		_toasts.append({"text": t, "c": c, "t": 3.2 + t.length() * 0.02, "n": 1})
		if _toasts.size() > TOASTS:
			_toasts.pop_front())
	Events.prompt.connect(func(t: String, _a: String) -> void: _prompt = t)
	Events.damage_dealt.connect(func(p: Vector3, a: int, crit: bool) -> void:
		_dmg.append({"p": p, "a": str(a), "crit": crit, "t": 0.0, "dx": randf_range(-26, 26)})
		if _dmg.size() > 14:
			_dmg.pop_front())
	Events.player_hurt.connect(func(_a: int, from: Vector3) -> void:
		_hurt = 1.0
		if player:
			var d := player.head.global_transform.affine_inverse() * from
			_hurt_dir = atan2(d.x, -d.z))
	Events.hit_confirm.connect(func(s: bool) -> void:
		_confirm = 1.0
		_strong = s)


func headline(title: String, sub: String) -> void:
	_title = title
	_sub = sub
	_title_t = 4.5


func _process(delta: float) -> void:
	_hurt = maxf(0.0, _hurt - delta * 1.8)
	_confirm = maxf(0.0, _confirm - delta * 6.0)
	_time += delta
	_coin = maxf(0.0, _coin - delta * 4.0)
	_bagged = maxf(0.0, _bagged - delta * 4.0)
	_swapped = maxf(0.0, _swapped - delta * 5.0)
	if roundi(_money) != Game.money:
		_coin = 1.0
	if _bag_n != Game.bag_count():
		_bag_n = Game.bag_count()
		_bagged = 1.0
	if player and _quick != player.quick:
		_quick = player.quick
		_swapped = 1.0
	if craft and craft.step == ForgeGame.Step.SHOW:
		_shown_t = _shown_t + delta if _shown == craft.result else 0.0
		_shown = craft.result
	_title_t -= delta
	_money = move_toward(_money, Game.money, maxf(40.0, absf(Game.money - _money) * 4.0) * delta)
	for t: Dictionary in _toasts:
		t.t -= delta
	while not _toasts.is_empty() and _toasts[0].t <= 0.0:
		_toasts.pop_front()
	for d: Dictionary in _dmg:
		d.t += delta
	while not _dmg.is_empty() and _dmg[0].t > 0.8:
		_dmg.pop_front()
	if player:
		_hp_lag = maxf(player.hp / player.max_hp(), _hp_lag - delta * 0.45)
	queue_redraw()


func _text(f: Font, p: Vector2, s: String, size_: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(f, p, s, align, w, size_, 6, Color(0.13, 0.075, 0.07, 0.95 * c.a))
	draw_string(f, p, s, align, w, size_, c)


## Jauge dans son cadre de fer. Renvoie le rectangle utile, pour y poser des repères.
func _gauge(r: Rect2) -> Rect2:
	return Rect2(r.position + r.size * Vector2(0.065, 0.31), r.size * Vector2(0.88, 0.46))


func _bar(r: Rect2, k: float, lag: float, c: Color) -> void:
	var g := _gauge(r)
	draw_rect(g.grow(2), Color(0.16, 0.10, 0.09, 0.88))
	if lag > k:
		draw_rect(Rect2(g.position, Vector2(g.size.x * lag, g.size.y)), Color(0.96, 0.78, 0.50))
	var w := g.size.x * clampf(k, 0, 1)
	draw_rect(Rect2(g.position, Vector2(w, g.size.y)), c)
	draw_rect(Rect2(g.position, Vector2(w, g.size.y * 0.32)), Color(1, 0.95, 0.8, 0.28))
	draw_rect(Rect2(g.position + Vector2(0, g.size.y * 0.74), Vector2(w, g.size.y * 0.26)), Color(0.15, 0.03, 0.06, 0.25))
	draw_texture_rect(UiTheme.art("jauge"), r, false)


## Étiquette de papier centrée sur `x`, avec une touche facultative. Renvoie sa largeur.
func _label(x: float, y: float, s: String, key := "", sz := 25, centered := true) -> float:
	var f := UiTheme.bold_font
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var kw := maxf(f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 16.0, 32.0) + 12.0 if key else 0.0
	var w := tw + kw + 56.0
	var h := sz + 27.0
	if centered:
		x -= w * 0.5
	UiTheme.paper(self, Rect2(x, y, w, h))
	if key:
		UiTheme.key(self, Vector2(x + 28, y + h * 0.5 + 8), key, 20)
	draw_string(f, Vector2(x + 28 + kw, y + h * 0.5 + sz * 0.34), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, UiTheme.INK)
	return w


func _draw() -> void:
	if player == null or not show_all:
		return
	var s := size
	var f := UiTheme.text_font
	var b := UiTheme.bold_font
	var hpk := player.hp / player.max_hp()
	var low := clampf(1.0 - hpk / 0.3, 0.0, 1.0) * (0.35 + 0.15 * sin(Time.get_ticks_msec() * 0.006)) if player.in_cave else 0.0
	if _hurt > 0.0 or low > 0.0:
		draw_texture_rect(_vignette, Rect2(Vector2.ZERO, s), false, Color(0.62, 0.14, 0.10, maxf(_hurt * 0.75, low)))
	if _hurt > 0.0:
		var c := s * 0.5
		var a := _hurt_dir - PI * 0.5
		draw_arc(c, 120, a - 0.35, a + 0.35, 14, Color(1, 0.25, 0.15, _hurt), 7, true)
	if craft and craft.active():
		_draw_forge(s)
		_draw_toasts(s, f)
		return
	# Viseur
	var m := s * 0.5
	draw_circle(m, 2.6, Color(0, 0, 0, 0.5))
	draw_circle(m, 1.8, Color(1, 0.96, 0.85, 0.9))
	if _confirm > 0.0:
		var cc := (UiTheme.GOLD if _strong else Color.WHITE) * Color(1, 1, 1, _confirm)
		var r := 9.0 + 7.0 * _confirm
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(m + d * r * 0.6, m + d * r, cc, 2.5, true)
	if player.in_cave:
		_draw_cave(s, f, b, hpk)
	# Or
	var gold := UiTheme.num(roundi(_money))
	var gw := b.get_string_size(gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	UiTheme.stick(self, "piece", Vector2(s.x - 52 - gw - 14, 48), 48.0 * (1.0 + 0.18 * _coin), Color.WHITE, sin(_time * 30.0) * 0.12 * _coin)
	_text(b, Vector2(s.x - 34 - gw, 60), gold, 34, UiTheme.GOLD)
	_text(UiTheme.hand_font, Vector2(s.x - 334, 92), "Jour %d" % Game.day, 25, UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	var goal := objective()
	if goal:
		_goal(goal)
	if _prompt:
		_label(m.x, m.y + 66, _prompt, Controls.glyph("interact"))
	for d: Dictionary in _dmg:
		var cam := player.cam
		if cam.is_position_behind(d.p):
			continue
		var k: float = d.t / 0.8
		var p := cam.unproject_position(d.p) * (s / get_viewport_rect().size) + Vector2(d.dx * k, -70.0 * ease(k, 0.35))
		var sz := int((38 if d.crit else 27) * (1.25 - 0.25 * minf(k * 6.0, 1.0)))
		_text(b, p, d.a, sz, Color(1, 0.72, 0.25, 1 - k * k) if d.crit else Color(1, 0.97, 0.9, 1 - k * k))
	_draw_toasts(s, f)
	if _title_t > 0.0:
		var a := clampf(_title_t, 0, 1) * clampf((4.5 - _title_t) * 2.0, 0, 1)
		# Le nom du lieu s'écrit sur un coup de pinceau.
		var k := 1.0 - pow(1.0 - clampf((4.5 - _title_t) * 2.4, 0.0, 1.0), 3.0)
		var tw := UiTheme.title_font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 66).x + 150.0
		draw_texture_rect_region(UiTheme.art("pinceau"), Rect2(m.x - tw * 0.5, s.y * 0.30 - 72, tw * k, 96), Rect2(0, 0, 1000 * k, 120), Color(1, 1, 1, a))
		draw_string(UiTheme.title_font, Vector2(0, s.y * 0.30), _title, HORIZONTAL_ALIGNMENT_CENTER, s.x, 66, Color(UiTheme.INK, a))
		_text(UiTheme.hand_font, Vector2(0, s.y * 0.30 + 58), _sub, 31, Color(UiTheme.LIGHT, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)


func _draw_toasts(s: Vector2, f: Font) -> void:
	var y := s.y * 0.5 - 10.0
	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		_text(f, Vector2(s.x - 730, y), t.text + ("  ×%d" % t.n if t.n > 1 else ""), 22, Color(t.c, clampf(t.t, 0, 1)), HORIZONTAL_ALIGNMENT_RIGHT, 700)
		y -= 30


## Conseil du moment, tenu par Raty.
func _goal(t: String) -> void:
	var f := UiTheme.hand_font
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 86.0
	# Sous terre, son portrait est déjà près de la vie.
	var face := not player.in_cave
	var x := 50.0 if face else 24.0
	w -= 0.0 if face else 26.0
	UiTheme.paper(self, Rect2(x, 24, w, 52))
	draw_string(f, Vector2(x + (58.0 if face else 32.0), 59), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiTheme.INK)
	if face:
		UiTheme.stick(self, "raty", Vector2(60, 50), 78.0, Color.WHITE, sin(_time * 1.6) * 0.06)


func _draw_cave(s: Vector2, _f: Font, b: Font, hpk: float) -> void:
	# Raty encaisse : il tremble quand on le tape, il pâlit quand ça va mal.
	var bad := clampf(1.0 - hpk / 0.35, 0.0, 1.0)
	var jolt := Vector2(sin(_time * 71.0), cos(_time * 57.0)) * (9.0 * _hurt + 1.5 * bad)
	var face := Vector2(84, s.y - 82)
	_bar(Rect2(116, s.y - 112, 330, 50), hpk, _hp_lag, Color(0.80, 0.23, 0.17))
	_text(b, Vector2(116, s.y - 79), "%d / %d" % [ceili(player.hp), int(player.max_hp())], 19, UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 330)
	_bar(Rect2(120, s.y - 66, 250, 34), player.stamina / player.max_stamina(), 0.0, Color(0.60, 0.72, 0.29))
	UiTheme.stick(self, "raty", face + jolt, 128.0, Color(1.0, 1.0 - 0.45 * _hurt, 1.0 - 0.45 * _hurt).lerp(Color(0.80, 0.86, 0.95), bad * 0.5), sin(_time * 1.5) * 0.04 + _hurt * 0.2)
	var x := 150.0
	for k: String in player.buffs:
		var left: float = player.buffs[k]
		if left < 8.0 and fmod(left, 0.6) < 0.2:
			x += 74.0
			continue
		UiTheme.stick(self, "case", Vector2(x, s.y - 148), 56.0, Color(1.0, 0.95, 0.85))
		UiTheme.stick(self, _buff_icon(k), Vector2(x, s.y - 150), 56.0)
		_text(b, Vector2(x - 34, s.y - 114), "%d s" % ceili(left), 18, UiTheme.GOOD, HORIZONTAL_ALIGNMENT_CENTER, 68)
		x += 74.0
	# Objet rapide et sac.
	var n: int = Game.pouch.get(player.quick, 0)
	var q := Vector2(s.x - 82, s.y - 84)
	UiTheme.stick(self, "case_choix", q, 100.0)
	UiTheme.stick(self, player.quick, q, 90.0 * (1.0 + 0.2 * _swapped), Color.WHITE if n else Color(0.6, 0.52, 0.45, 0.55), sin(_time * 26.0) * 0.1 * _swapped)
	if n:
		BookMenu._count(self, q + Vector2(45, 41), n, 25)
	UiTheme.key(self, q + Vector2(-58, -36), Controls.glyph("use_item"), 18)
	_text(UiTheme.hand_font, Vector2(s.x - 350, s.y - 142), Db.item_name(player.quick), 24, UiTheme.LIGHT if n else Color(0.80, 0.74, 0.64), HORIZONTAL_ALIGNMENT_RIGHT, 316)
	var full := Game.bag_count() >= int(Game.stat("sac"))
	var g := Vector2(s.x - 206, s.y - 84)
	UiTheme.stick(self, "sac", g, 92.0 * (1.0 + 0.16 * _bagged), Color.WHITE, sin(_time * 14.0) * 0.07 if full else 0.0)
	_text(b, g + Vector2(-60, 58), "%d / %d" % [Game.bag_count(), int(Game.stat("sac"))], 23, UiTheme.BAD if full else UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 120)


## Le plat qui donne cet effet sert d'icône.
func _buff_icon(k: String) -> String:
	for id: String in Db.ITEMS:
		if Db.ITEMS[id].get("buff", [""])[0] == k:
			return id
	return "eclair"


## Prochaine étape utile, déduite de l'état : sert de tutoriel sans interrompre.
func objective() -> String:
	if player.in_cave:
		if Game.deepest == 0 and Game.bag_count() == 0 and Game.stock.is_empty():
			return "Mine un filon : vise le point qui brille"
		if Game.bag_count() >= int(Game.stat("sac")):
			return "Sac plein : remonte par la corde"
		return ""
	var forge := player.get_parent() as ForgeScene
	if forge and forge.shop.opened:
		return "Boutique ouverte : encaisse au comptoir"
	var sellable := not Game.crafted.is_empty()
	var stocked: bool = Game.shelf.any(func(x: Variant) -> bool: return x != null)
	if sellable:
		return "Expose tes objets sur un étal"
	var forgeable := false
	for m: String in Db.METAL_ORDER:
		if Game.stock.get(m, 0) >= 2:
			forgeable = true
	if forgeable:
		return "Forge avant d'ouvrir" if not stocked else "Forge encore, ou ouvre la boutique"
	if stocked:
		return "Ouvre la boutique, au comptoir"
	return "Descends dans la grotte chercher du minerai" if Game.chantier.get("dug", {}) else "Creuse la roche à la pioche, ou descends dans la grotte"


const COLD := Color(0.24, 0.10, 0.12)
const HOT := Color(0.94, 0.36, 0.12)
const WHITE_HOT := Color(1.0, 0.94, 0.70)


## Jauge de braise : du métal froid au blanc, une fenêtre à viser, une aiguille.
func _ember(c: Vector2, w: float, k: float, lo: float, hi: float, fill := -1.0) -> void:
	var r := Rect2(c.x - w * 0.5, c.y - w * 0.06, w, w * 0.12)
	var g := _gauge(r)
	const N := 24
	for i in N:
		# Des aplats, comme le reste du dessin.
		var t := (i + 0.5) / N
		var col := COLD.lerp(HOT, clampf(t * 1.7, 0, 1)).lerp(WHITE_HOT, clampf(t * 2.4 - 1.4, 0, 1))
		draw_rect(Rect2(g.position.x + g.size.x * i / N, g.position.y - 2, g.size.x / N + 1, g.size.y + 4), col)
	var z := Rect2(g.position.x + g.size.x * lo, g.position.y - 2, g.size.x * (hi - lo), g.size.y + 4)
	var good := k >= lo and k <= hi
	draw_rect(z, Color(0.80, 0.93, 0.45, 0.75 if good else 0.42))
	draw_texture_rect(UiTheme.art("jauge"), r, false)
	for x: float in [z.position.x, z.end.x]:
		draw_line(Vector2(x, r.position.y - 4), Vector2(x, r.end.y + 4), UiTheme.INK, 8.0)
		draw_line(Vector2(x, r.position.y - 2), Vector2(x, r.end.y + 2), UiTheme.GOOD, 4.0)
	if fill >= 0.0:
		var h := Rect2(z.position.x, r.end.y + 10, z.size.x, 12)
		draw_rect(h.grow(3), UiTheme.INK)
		draw_rect(Rect2(h.position, Vector2(h.size.x * clampf(fill, 0, 1), h.size.y)), UiTheme.GOOD)
	var p := Vector2(g.position.x + g.size.x * k, r.position.y + 8)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 21), p + Vector2(-19, -21), p + Vector2(19, -21)]), UiTheme.INK)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 13), p + Vector2(-12, -16), p + Vector2(12, -16)]), UiTheme.GOLD if good else UiTheme.LIGHT)
	draw_line(p + Vector2(0, 14), p + Vector2(0, r.size.y - 16), UiTheme.INK, 5.0)


func _draw_forge(s: Vector2) -> void:
	var c := Vector2(s.x * 0.5, s.y * 0.76)
	var act := Controls.glyph("attack")
	match craft.step:
		ForgeGame.Step.HEAT:
			_ember(c, 640.0, craft.temp, craft.target - 0.09, craft.target + 0.09, craft.hold)
			_label(c.x, s.y - 96, "Maintiens pour souffler, garde l'aiguille dans la zone", act)
		ForgeGame.Step.HAMMER:
			var h := s * Vector2(0.5, 0.52)
			var near := absf(craft.ring) <= 0.07
			UiTheme.stick(self, "cible", h, 128.0 * (1.1 if near else 1.0))
			# L'anneau qui se referme rejoint le milieu du laiton.
			var rr := maxf(52.0 + maxf(craft.ring, -0.28) * 150.0, 4.0)
			draw_arc(h, rr, 0, TAU, 56, UiTheme.INK, 12, true)
			draw_arc(h, rr, 0, TAU, 56, UiTheme.GOOD if near else UiTheme.LIGHT, 6, true)
			var total: int = Db.RECIPES[craft.recipe].hits
			for i in total:
				var q := Vector2(c.x + (i - (total - 1) * 0.5) * 50.0, s.y - 134)
				UiTheme.stick(self, "etoile", q, 44.0, Color.WHITE if i < total - craft.hits_left else Color(0.22, 0.15, 0.14, 0.75))
			_label(c.x, s.y - 96, "Frappe quand les cercles se touchent", act)
		ForgeGame.Step.QUENCH:
			_ember(c, 580.0, craft.glow, 0.38, 0.52)
			_label(c.x, s.y - 96, "Trempe quand la lame passe au rouge cerise", act)
		ForgeGame.Step.SHOW:
			_draw_result(s, act)
	if craft.judge_t > 0.0 and craft.step != ForgeGame.Step.SHOW:
		var col := UiTheme.GOLD if craft.judge == "Parfait !" else (UiTheme.GOOD if craft.judge == "Bien" else UiTheme.BAD)
		var t := 0.7 - craft.judge_t
		var z := 1.0 + 0.5 * exp(-t * 16.0)
		draw_set_transform(Vector2(s.x * 0.5, s.y * 0.33 - 34 * t), -0.06, Vector2(z, z))
		var a := clampf(craft.judge_t * 3, 0, 1)
		draw_string_outline(UiTheme.title_font, Vector2(-300, 0), craft.judge, HORIZONTAL_ALIGNMENT_CENTER, 600, 66, 18, Color(UiTheme.INK, a))
		draw_string(UiTheme.title_font, Vector2(-300, 0), craft.judge, HORIZONTAL_ALIGNMENT_CENTER, 600, 66, Color(col, a))
		draw_set_transform(Vector2.ZERO)


## La pièce finie : son nom, son tampon de qualité et ce qu'elle vaut.
func _draw_result(s: Vector2, act: String) -> void:
	var it := craft.result
	var q: Dictionary = Db.QUALITIES[it.quality]
	var name_ := Db.craft_name(it).get_slice(" (", 0)
	var w := maxf(UiTheme.title_font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x + 170.0, 480.0)
	var drop := 340.0 * pow(1.0 - clampf(_shown_t * 3.0, 0.0, 1.0), 3.0)
	var y := s.y - 262.0 + drop
	UiTheme.paper(self, Rect2(s.x * 0.5 - w * 0.5, y, w, 118))
	draw_string(UiTheme.title_font, Vector2(0, y + 57), name_, HORIZONTAL_ALIGNMENT_CENTER, s.x, 48, UiTheme.INK)
	var worth := "Vaut environ %s or" % UiTheme.num(Db.fair_price(it))
	draw_string(UiTheme.hand_font, Vector2(0, y + 93), worth, HORIZONTAL_ALIGNMENT_CENTER, s.x, 28, UiTheme.RUST)
	if _shown_t > 0.45:
		Fiche._stamp(self, Vector2(s.x * 0.5 + w * 0.5 - 40, y + 4), q.name, UiTheme.on_paper(q.color), _shown_t - 0.45, Color(0.985, 0.94, 0.81))
	_label(s.x * 0.5, s.y - 96, "Continuer", act)
