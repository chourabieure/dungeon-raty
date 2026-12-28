class_name Hud
extends Control
## Affichage tête haute, dessiné en un seul _draw. Aucun nœud créé par notification.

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


func _bar(r: Rect2, k: float, lag: float, c: Color) -> void:
	draw_rect(r.grow(3), Color(0.945, 0.895, 0.775))
	draw_rect(r.grow(3), UiTheme.LINE, false, 3)
	if lag > k:
		draw_rect(Rect2(r.position, Vector2(r.size.x * lag, r.size.y)), Color(0.90, 0.62, 0.42))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), c)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y * 0.35)), Color(1, 1, 1, 0.16))


func _badge(p: Vector2, s: String, size_ := 20) -> float:
	var f := UiTheme.bold_font
	var w := maxf(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x + 16, size_ + 12)
	var r := Rect2(p - Vector2(0, size_ + 1), Vector2(w, size_ + 10))
	draw_style_box(UiTheme.box(Color(0.93, 0.87, 0.74), Color(0.3, 0.2, 0.12), 2, 6 if not Controls.pad else 14, 0), r)
	draw_string(f, p + Vector2(0, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, size_, Color(0.14, 0.09, 0.06))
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
	_text(b, Vector2(s.x - 330, 48), "%d or" % roundi(_money), 30, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_text(f, Vector2(s.x - 330, 74), "Jour %d" % Game.day, 19, Color(0.80, 0.74, 0.64), HORIZONTAL_ALIGNMENT_RIGHT, 300)
	var goal := objective()
	if goal:
		_text(f, Vector2(30, 44), goal, 21, Color(UiTheme.LIGHT, 0.9))
	if _prompt:
		var g := Controls.glyph("interact")
		var tw := f.get_string_size(_prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x := m.x - (tw + 48) * 0.5
		var w := _badge(Vector2(x, m.y + 92), g)
		_text(f, Vector2(x + w + 12, m.y + 92), _prompt, 24, UiTheme.LIGHT)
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
		_text(UiTheme.title_font, Vector2(0, s.y * 0.30), _title, 68, Color(UiTheme.GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_text(f, Vector2(0, s.y * 0.30 + 40), _sub, 25, Color(UiTheme.LIGHT, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)


func _draw_toasts(s: Vector2, f: Font) -> void:
	var y := s.y * 0.5 - 10.0
	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		_text(f, Vector2(s.x - 730, y), t.text + ("  ×%d" % t.n if t.n > 1 else ""), 22, Color(t.c, clampf(t.t, 0, 1)), HORIZONTAL_ALIGNMENT_RIGHT, 700)
		y -= 30


func _draw_cave(s: Vector2, f: Font, b: Font, hpk: float) -> void:
	var y := s.y - 62.0
	_bar(Rect2(32, y, 300, 18), hpk, _hp_lag, Color(0.78, 0.28, 0.20))
	draw_string(b, Vector2(40, y + 15), "%d" % ceili(player.hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiTheme.LIGHT if hpk > 0.12 else UiTheme.INK)
	_bar(Rect2(32, y + 28, 230, 9), player.stamina / player.max_stamina(), 0.0, Color(0.56, 0.66, 0.30))
	var bx := 32.0
	for k: String in player.buffs:
		_text(f, Vector2(bx, y - 14), "%s %d s" % [Db.BUFFS[k].get_slice(" :", 0), ceili(player.buffs[k])], 18, UiTheme.GOOD)
		bx += 130
	var n: int = Game.pouch.get(player.quick, 0)
	var full := Game.bag_count() >= int(Game.stat("sac"))
	_text(b, Vector2(s.x - 330, y + 34), "Sac %d / %d" % [Game.bag_count(), int(Game.stat("sac"))], 23, UiTheme.BAD if full else UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	var name_ := "%s ×%d" % [Db.item_name(player.quick), n]
	var tw := f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	_text(f, Vector2(s.x - 30 - tw, y), name_, 21, UiTheme.LIGHT if n else Color(0.80, 0.74, 0.64))
	_badge(Vector2(s.x - 30 - tw - 42, y), Controls.glyph("use_item"), 17)


## Prochaine étape utile, déduite de l'état : sert de tutoriel sans interrompre.
func objective() -> String:
	if player.in_cave:
		if Game.deepest == 0 and Game.bag_count() == 0 and Game.stock.is_empty():
			return "Mine un filon : vise le point qui brille"
		if Game.bag_count() >= int(Game.stat("sac")):
			return "Sac plein : remonte par la corde"
		return ""
	var sellable := not Game.crafted.is_empty()
	var stocked: bool = Game.shelf.any(func(x: Variant) -> bool: return x != null)
	if sellable:
		return "Expose tes objets sur les présentoirs"
	var forgeable := false
	for m: String in Db.METAL_ORDER:
		if Game.stock.get(m, 0) >= 2:
			forgeable = true
	if forgeable:
		return "Forge au fourneau avant d'ouvrir" if not stocked else "Forge encore, ou ouvre la boutique"
	if stocked:
		return "Ouvre la boutique, à la porte"
	return "Descends à la cave chercher du minerai"


func _draw_forge(s: Vector2) -> void:
	var f := UiTheme.text_font
	var c := Vector2(s.x * 0.5, s.y * 0.72)
	var act := Controls.glyph("attack")
	match craft.step:
		ForgeGame.Step.HEAT:
			var r := Rect2(c.x - 260, c.y, 520, 26)
			draw_rect(r.grow(4), Color(0.05, 0.035, 0.03, 0.9))
			for i in 52:
				var k := i / 51.0
				draw_rect(Rect2(r.position.x + i * 10, r.position.y, 10, 26), Color(0.25, 0.05, 0.03).lerp(Color(1, 0.55, 0.12), k).lerp(Color(1, 0.95, 0.75), clampf(k * 2 - 1.1, 0, 1)))
			var zx := r.position.x + craft.target * 520
			draw_rect(Rect2(zx - 47, r.position.y - 7, 94, 40), Color(0.75, 1, 0.5, 0.95), false, 4)
			draw_rect(Rect2(r.position.x + craft.temp * 520 - 3, r.position.y - 12, 6, 50), Color.WHITE)
			draw_rect(Rect2(zx - 47, r.position.y + 40, 94 * clampf(craft.hold, 0, 1), 7), UiTheme.GOOD)
			_text(f, Vector2(0, c.y + 92), "Maintiens %s pour souffler, garde l'aiguille dans la zone" % act, 24, UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		ForgeGame.Step.HAMMER:
			var h := s * Vector2(0.5, 0.52)
			draw_arc(h, 46, 0, TAU, 48, Color(1, 0.85, 0.5, 0.95), 5, true)
			var rr := 46.0 + maxf(craft.ring, -0.28) * 150.0
			draw_arc(h, maxf(rr, 4), 0, TAU, 56, Color(1, 1, 1, 0.95) if absf(craft.ring) > 0.07 else UiTheme.GOOD, 4, true)
			_text(f, Vector2(0, c.y + 92), "%s quand les cercles se touchent   ·   encore %d" % [act, craft.hits_left], 24, UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		ForgeGame.Step.QUENCH:
			var r := Rect2(c.x - 220, c.y, 440, 24)
			draw_rect(r.grow(4), Color(0.05, 0.035, 0.03, 0.9))
			for i in 44:
				var k := i / 43.0
				draw_rect(Rect2(r.position.x + i * 10, r.position.y, 10, 24), Color(0.18, 0.05, 0.05).lerp(Color(1, 0.35, 0.08), k).lerp(Color(1, 0.95, 0.7), clampf(k * 2 - 1, 0, 1)))
			draw_rect(Rect2(r.position.x + 0.38 * 440, r.position.y - 7, 0.14 * 440, 38), Color(0.75, 1, 0.5), false, 4)
			draw_rect(Rect2(r.position.x + craft.glow * 440 - 3, r.position.y - 12, 6, 48), Color.WHITE)
			_text(f, Vector2(0, c.y + 92), "%s pour tremper quand la lame passe au rouge cerise" % act, 24, UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		ForgeGame.Step.SHOW:
			var q: Dictionary = Db.QUALITIES[craft.result.quality]
			_text(UiTheme.title_font, Vector2(0, s.y * 0.24), q.name, 66, q.color, HORIZONTAL_ALIGNMENT_CENTER, s.x)
			_text(f, Vector2(0, s.y * 0.24 + 40), Db.craft_name(craft.result).get_slice(" (", 0), 28, UiTheme.LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x)
			_text(f, Vector2(0, c.y + 92), "%s pour continuer" % act, 24, Color(0.80, 0.74, 0.64), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if craft.judge_t > 0.0 and craft.step != ForgeGame.Step.SHOW:
		var col := UiTheme.GOLD if craft.judge == "Parfait !" else (UiTheme.GOOD if craft.judge == "Bien" else UiTheme.BAD)
		_text(UiTheme.title_font, Vector2(0, s.y * 0.36 - 30 * (0.7 - craft.judge_t)), craft.judge, 50, Color(col, clampf(craft.judge_t * 3, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
