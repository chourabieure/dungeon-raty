class_name BookMenu
extends ListMenu
## Le carnet ouvert : la liste ou la grille à gauche, la fiche de la sélection à droite, des onglets de tissu en haut.
## `layout` : "grille" (vignettes), "liste" (lignes) ou "strates" (coupe de la grotte).

const BOOK := Rect2(50, 4, 1500, 865)
const LEFT_PAGE := Rect2(180, 146, 558, 596)
const RIGHT_PAGE := Rect2(862, 146, 558, 596)
const FLIP := 0.30
const TAB_COLORS := [Color(0.80, 0.33, 0.22), Color(0.88, 0.62, 0.24), Color(0.47, 0.60, 0.29), Color(0.33, 0.53, 0.62), Color(0.55, 0.38, 0.56)]

var _book: Control
var _flip := 9.0
var _way := 1
## Rectangles de la dernière image, en coordonnées du livre : servent à la souris.
var _cells: Array[Rect2] = []
var _tab_rects: Array[Rect2] = []
var _arrows: Array[Rect2] = []
var _button := Rect2()


func _ready() -> void:
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://src/ui/flou.gdshader")
	veil.material = m
	add_child(veil)
	_book = Control.new()
	_book.mouse_filter = MOUSE_FILTER_IGNORE
	_book.size = BASE
	_book.pivot_offset = BASE * 0.5
	add_child(_book)
	_book.draw.connect(_paint)
	super()
	resized.connect(func() -> void: _book.position = origin())
	_book.position = origin()
	_book.rotation = -0.05
	_book.position.y += 760.0
	m.set_shader_parameter("force", 0.0)
	var tw := create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("force", k), 0.0, 1.0, 0.22)
	tw.tween_property(_book, "position:y", origin().y, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_book, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Sfx.ui("livre", -8.0)


func _leave() -> void:
	Sfx.ui("livre", -14.0, 0.85)
	var tw := create_tween().set_parallel()
	tw.tween_property(_book, "position:y", _book.position.y + 820.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(queue_free)


func per_page() -> int:
	return cols() * int(_data.get("lines", 6)) if _data.get("layout", "liste") == "grille" else 999


func _turned(way: int) -> void:
	_flip = 0.0
	_way = signi(way)
	Sfx.ui("page", -7.0)


func _process(delta: float) -> void:
	_flip += delta
	super(delta)
	_book.queue_redraw()


func hit(p: Vector2) -> int:
	var q := p - _book.position
	for i in _cells.size():
		if _cells[i].has_point(q):
			return i + _page * per_page()
	return -1


func click(p: Vector2) -> void:
	var q := p - _book.position
	for i in _tab_rects.size():
		if _tab_rects[i].has_point(q):
			_switch(i)
			return
	for i in _arrows.size():
		if _arrows[i].has_point(q):
			var to := posmod(_page + (1 if i else -1), pages())
			select(to * per_page())
			return
	if _button.has_point(q):
		_activate(row())
		return
	super(p)


func on_left_arrow(p: Vector2) -> bool:
	return (p - _book.position).x < LEFT_PAGE.end.x - 105.0


# --- Dessin ----------------------------------------------------------------------------------------------------------

func _paint() -> void:
	var c := _book
	c.draw_texture_rect(UiTheme.art("livre_cuir"), BOOK, false)
	_paint_tabs(c)
	c.draw_texture_rect(UiTheme.art("livre_pages"), BOOK, false)
	_cells.clear()
	_arrows.clear()
	var y := _paint_header(c)
	match _data.get("layout", "liste"):
		"grille": _paint_grid(c, y)
		"strates": _paint_strata(c, y)
		_: _paint_list(c, y)
	_button = Fiche.paint(c, RIGHT_PAGE, row(), _data.get("fiche", {}), {"t": _time, "since": _since, "deny": _deny, "press": _press, "sure": _sure == _focus})
	UiTheme.stick(c, "ruban", Vector2(716, 824), 128.0, Color.WHITE, sin(_time * 1.3) * 0.015)
	if _data.get("money", true):
		var s := UiTheme.num(Game.money)
		var w := UiTheme.bold_font.get_string_size(s, UiTheme.LEFT, -1, 30).x
		UiTheme.stick(c, "piece", Vector2(RIGHT_PAGE.end.x - w - 28, 170), 42.0)
		c.draw_string(UiTheme.bold_font, Vector2(RIGHT_PAGE.end.x - w, 180), s, UiTheme.LEFT, -1, 30, UiTheme.INK)
	if _flip < FLIP:
		_paint_flip(c, _flip / FLIP)
	draw_hints(c, Vector2(800, 888))


func _paint_tabs(c: CanvasItem) -> void:
	_tab_rects.clear()
	if tabs.size() < 2:
		return
	for i in tabs.size():
		var d: Dictionary = tabs[i] if tabs[i] is Dictionary else {"text": tabs[i]}
		var on := i == tab
		var top := 10.0 if on else 24.0
		if on:
			top -= 8.0 * maxf(0.0, 1.0 - _since * 5.0)
		var r := Rect2(196 + i * 104, top, 98, 110)
		_tab_rects.append(Rect2(r.position, Vector2(98, 90)))
		var col: Color = d.get("color", TAB_COLORS[i % TAB_COLORS.size()])
		c.draw_texture_rect(UiTheme.art("onglet"), r, false, col if on else col.darkened(0.28))
		if d.has("icon"):
			UiTheme.stick(c, d.icon, r.position + Vector2(49, 40 if on else 36), 56.0 if on else 48.0, Color.WHITE if d.get("known", true) else Color(0.5, 0.42, 0.38))
		if d.get("n", 0) > 0:
			_count(c, r.position + Vector2(92, 64), d.n, 21)


func _paint_header(c: CanvasItem) -> float:
	var p := LEFT_PAGE
	var count: String = _data.get("count", "")
	var cw := 0.0
	if count:
		cw = UiTheme.bold_font.get_string_size(count, UiTheme.LEFT, -1, 23).x
		c.draw_string(UiTheme.bold_font, Vector2(p.end.x - cw, 184), count, UiTheme.LEFT, -1, 23, UiTheme.DIM)
	UiTheme.write(c, UiTheme.title_font, Vector2(p.position.x, 186), _data.get("title", ""), 46, UiTheme.RUST, UiTheme.LEFT, p.size.x - cw - 16.0)
	var y := 198.0
	var sub: String = _data.get("subtitle", "")
	if sub:
		y += UiTheme.wrap(c, UiTheme.hand_font, Vector2(p.position.x, y), sub, 23, UiTheme.DIM, p.size.x) + 10.0
	else:
		y += 8.0
	return y


static func _count(c: CanvasItem, p: Vector2, n: int, sz: int) -> void:
	var s := "×%d" % n
	var w := UiTheme.bold_font.get_string_size(s, UiTheme.LEFT, -1, sz).x
	c.draw_string_outline(UiTheme.bold_font, p - Vector2(w, 0), s, UiTheme.LEFT, -1, sz, 9, Color(1.0, 0.965, 0.87))
	c.draw_string(UiTheme.bold_font, p - Vector2(w, 0), s, UiTheme.LEFT, -1, sz, UiTheme.INK)


func _paint_grid(c: CanvasItem, y: float) -> void:
	var p := LEFT_PAGE
	var n := cols()
	var lines := ceili(minf(_rows.size(), per_page()) / float(n))
	var room := p.end.y - y - (40.0 if pages() > 1 else 0.0)
	var foot: float = _data.get("foot", 0.0)
	var s := minf(minf(p.size.x / n, room / maxi(1, int(_data.get("lines", 6)) if pages() > 1 else lines)), _data.get("cell", 186.0))
	var h := s + foot
	var x0 := p.position.x + (p.size.x - s * n) * 0.5
	var from := _page * per_page()
	var chosen := -1
	for i in mini(_rows.size() - from, per_page()):
		var r := Rect2(x0 + (i % n) * s, y + (i / n) * h, s, h)
		_cells.append(r)
		if i + from == _focus:
			chosen = i
		else:
			_paint_cell(c, r, _rows[i + from], false)
	# La case choisie passe par-dessus ses voisines.
	if chosen >= 0:
		_paint_cell(c, _cells[chosen], row(), true)
	if _rows.is_empty():
		UiTheme.wrap(c, UiTheme.hand_font, Vector2(p.position.x, y + 150), _data.get("empty", ""), 30, UiTheme.DIM, p.size.x, UiTheme.CENTER)
	if pages() > 1:
		var m := Vector2(p.get_center().x, p.end.y - 6)
		c.draw_string(UiTheme.bold_font, m - Vector2(60, 0), "%d / %d" % [_page + 1, pages()], UiTheme.CENTER, 120, 24, UiTheme.INK)
		for i in 2:
			var a := m + Vector2(82 if i else -82, -8)
			_arrows.append(Rect2(a - Vector2(28, 22), Vector2(56, 44)))
			var k := 1.0 if i else -1.0
			c.draw_colored_polygon(PackedVector2Array([a + Vector2(-9 * k, -11), a + Vector2(11 * k, 0), a + Vector2(-9 * k, 11), a + Vector2(-4 * k, 0)]), UiTheme.RUST)


func _paint_cell(c: CanvasItem, r: Rect2, d: Dictionary, on: bool) -> void:
	var foot: float = _data.get("foot", 0.0)
	var s := r.size.x
	var m := r.position + Vector2(s, s) * 0.5
	var known: bool = d.get("known", true)
	var off: bool = d.get("off", false)
	var pop := 1.0
	if on:
		pop = 1.0 + 0.16 * exp(-_since * 9.0) * cos(_since * 26.0) - 0.07 * exp(-_press * 12.0)
		if _deny < 0.35:
			m.x += sin(_deny * 60.0) * 6.0 * (1.0 - _deny / 0.35)
		UiTheme.stick(c, "case_choix", m, s * 0.99 * pop)
	else:
		UiTheme.stick(c, "case", m, s * 0.95)
	var icon: String = d.get("icon", "")
	if icon:
		var tilt := sin(_time * 2.4) * 0.05 if on and known else 0.0
		var size_ := s * (0.86 if on else 0.80) * pop
		if known:
			UiTheme.stick(c, icon, m, size_, Color(1, 1, 1, 0.55) if off and not on else Color.WHITE, tilt)
		else:
			UiTheme.stick(c, silhouette(icon), m, size_, Color.WHITE)
	if d.get("n", 0) > 0:
		_count(c, r.position + Vector2(s - 9, s - 11), d.n, clampi(int(s * 0.2), 18, 27))
	if d.has("pips"):
		var a: int = d.pips[0]
		var b: int = d.pips[1]
		for i in b:
			var q := Vector2(m.x + (i - (b - 1) * 0.5) * 21.0, r.position.y + s + 4)
			c.draw_circle(q, 7.5, UiTheme.INK)
			c.draw_circle(q, 5.2, Color(0.93, 0.62, 0.22) if i < a else Color(0.93, 0.85, 0.68))
	if d.has("medal"):
		Fiche.medal(c, r.position + Vector2(15, 17), d.medal, 6.5)
	if foot > 0.0 and not d.has("pips"):
		var y := r.position.y + s + 13.0
		UiTheme.write(c, UiTheme.bold_font, Vector2(r.position.x + 4, y), d.get("text", ""), 21, UiTheme.DIM if off else UiTheme.INK, UiTheme.CENTER, s - 8)
		if d.has("tag"):
			UiTheme.write(c, UiTheme.bold_font, Vector2(r.position.x + 4, y + 23), d.tag, 21, UiTheme.DIM if off else UiTheme.RUST, UiTheme.CENTER, s - 8)
	elif foot > 0.0:
		UiTheme.write(c, UiTheme.bold_font, Vector2(r.position.x + 4, r.position.y + s + 33.0), d.get("text", ""), 21, UiTheme.INK, UiTheme.CENTER, s - 8)


## Nom de la silhouette d'une illustration : les pièces forgées partagent la même quel que soit le métal.
static func silhouette(icon: String) -> String:
	for id: String in Db.RECIPES:
		if icon.begins_with(id + "_"):
			return id + "_ombre"
	return icon + "_ombre"


func _paint_list(c: CanvasItem, y: float) -> void:
	var p := LEFT_PAGE
	var h := minf(_data.get("row_h", 62.0), (p.end.y - y) / maxi(1, _rows.size()))
	var sz := 28 if h > 54.0 else 23
	for i in _rows.size():
		var d: Dictionary = _rows[i]
		var r := Rect2(p.position.x - 14, y + i * h, p.size.x + 28, h)
		_cells.append(r)
		var on := i == _focus
		var off: bool = d.get("off", false)
		var x := 16.0
		if on:
			# Le coup de pinceau s'étale de gauche à droite.
			var k := 1.0 - pow(1.0 - clampf(_since * 6.5, 0.0, 1.0), 3.0)
			c.draw_texture_rect_region(UiTheme.art("pinceau"), Rect2(r.position + Vector2(0, 2), Vector2(r.size.x * k, h - 4)), Rect2(0, 0, 1000 * k, 120))
			x += 7.0 * k
			if _deny < 0.35:
				x += sin(_deny * 60.0) * 7.0 * (1.0 - _deny / 0.35)
		elif i < _rows.size() - 1 and _focus != i + 1:
			for q in range(int(r.position.x + 18), int(r.end.x - 18), 9):
				c.draw_line(Vector2(q, r.end.y), Vector2(q + 3, r.end.y), Color(UiTheme.DIM, 0.35), 1.5)
		if d.has("icon"):
			UiTheme.stick(c, d.icon if d.get("known", true) else silhouette(d.icon), Vector2(r.position.x + x + h * 0.42, r.get_center().y), h * 0.94, Color(1, 1, 1, 0.5) if off else Color.WHITE)
			x += h + 4.0
		var base := r.get_center().y + sz * 0.34
		var right: String = d.get("right", "")
		var rw := 0.0
		if d.has("gauge"):
			rw = _paint_gauge(c, r, d, on)
		elif d.has("edit"):
			rw = _paint_field(c, r, d, on, sz)
		elif right:
			var arrows := d.has("adjust")
			rw = minf(UiTheme.bold_font.get_string_size(right, UiTheme.LEFT, -1, sz - 3).x, r.size.x * 0.55)
			var rx := r.end.x - rw - (46.0 if arrows else 18.0)
			UiTheme.write(c, UiTheme.bold_font, Vector2(rx, base), right, sz - 3, UiTheme.DIM if off else UiTheme.RUST, UiTheme.LEFT, rw + 1.0)
			if arrows:
				_arrow_pair(c, rx - 18, r.end.x - 26, r.get_center().y, on)
				rw += 60.0
		var label: String = d.text
		if on and _sure == i:
			label = d.confirm
		UiTheme.write(c, UiTheme.bold_font if on else UiTheme.text_font, Vector2(r.position.x + x, base), label, sz, UiTheme.DIM if off else (UiTheme.RUST if on and _sure == i else UiTheme.INK), UiTheme.LEFT, r.size.x - x - rw - 34.0)


func _arrow_pair(c: CanvasItem, x0: float, x1: float, y: float, on: bool) -> void:
	var col := UiTheme.RUST if on else Color(UiTheme.DIM, 0.6)
	for k: int in [-1, 1]:
		var push := 3.0 * exp(-_press * 10.0) if on else 0.0
		var a := Vector2(x0 - push if k < 0 else x1 + push, y)
		c.draw_colored_polygon(PackedVector2Array([a + Vector2(-5 * k, -8), a + Vector2(7 * k, 0), a + Vector2(-5 * k, 8)]), col)


## Champ de texte : une ligne d'encre, le curseur clignote pendant la saisie.
func _paint_field(c: CanvasItem, r: Rect2, d: Dictionary, on: bool, sz: int) -> float:
	var w := 300.0
	var x := r.end.x - w - 18.0
	var y := r.get_center().y
	var live := on and typing
	c.draw_rect(Rect2(x, y - 21, w, 42), Color(1.0, 0.97, 0.88, 0.95 if live else 0.55))
	c.draw_line(Vector2(x, y + 21), Vector2(x + w, y + 21), UiTheme.RUST if live else UiTheme.INK, 3.0)
	var s: String = d.value
	var f := UiTheme.bold_font
	UiTheme.write(c, f, Vector2(x + 10, y + sz * 0.34), s if s else d.get("hint", ""), sz - 3, UiTheme.INK if s else Color(UiTheme.DIM, 0.8), UiTheme.LEFT, w - 24)
	if live and Controls.pad and s:
		var a := f.get_string_size(s.left(_caret), UiTheme.LEFT, -1, sz - 3).x
		var b := f.get_string_size(s.left(_caret + 1), UiTheme.LEFT, -1, sz - 3).x
		c.draw_rect(Rect2(x + 9 + a, y - 18, b - a + 2, 36), UiTheme.RUST, false, 2.5)
	elif live and fmod(_time, 0.9) < 0.5:
		var a := minf(f.get_string_size(s, UiTheme.LEFT, -1, sz - 3).x, w - 24)
		c.draw_line(Vector2(x + 13 + a, y - 14), Vector2(x + 13 + a, y + 14), UiTheme.RUST, 2.5)
	return w


func _paint_gauge(c: CanvasItem, r: Rect2, d: Dictionary, on: bool) -> float:
	var w := 130.0
	var x := r.end.x - w - 104.0
	var y := r.get_center().y
	c.draw_line(Vector2(x, y), Vector2(x + w, y), Color(UiTheme.DIM, 0.7), 4.0)
	c.draw_line(Vector2(x, y), Vector2(x + w * d.gauge, y), UiTheme.RUST, 6.0)
	c.draw_circle(Vector2(x + w * d.gauge, y), 9.5, UiTheme.INK)
	c.draw_circle(Vector2(x + w * d.gauge, y), 6.5, Color(0.98, 0.80, 0.42) if on else Color(0.95, 0.88, 0.70))
	_arrow_pair(c, x - 20, x + w + 20, y, on)
	UiTheme.write(c, UiTheme.bold_font, Vector2(r.end.x - 82, y + 7), d.right, 20, UiTheme.INK, UiTheme.RIGHT, 66)
	return w + 128.0


func _paint_strata(c: CanvasItem, y: float) -> void:
	var p := LEFT_PAGE
	var h := minf(104.0, (p.end.y - y) / maxi(1, _rows.size()))
	for i in _rows.size():
		var d: Dictionary = _rows[i]
		var on := i == _focus
		var r := Rect2(p.position.x, y + i * h, p.size.x, h)
		_cells.append(r)
		var known: bool = d.get("known", true)
		var tint := Color.WHITE if on else (Color(0.74, 0.70, 0.68) if known else Color(0.20, 0.16, 0.17))
		c.draw_texture_rect(UiTheme.art(d.art), r, false, tint)
		if not known:
			UiTheme.stick(c, "cadenas", r.position + Vector2(r.size.x * 0.56, h * 0.5), h * 0.62, Color(0.85, 0.80, 0.75))
	c.draw_rect(Rect2(p.position.x, y, p.size.x, h * _rows.size()), UiTheme.INK, false, 5.0)
	if _rows.is_empty():
		return
	var s := _cells[_focus].grow(3.0 + 3.0 * exp(-_since * 9.0))
	c.draw_rect(s, UiTheme.INK, false, 9.0)
	c.draw_rect(s, Color(0.98, 0.78, 0.36), false, 4.0)
	for i in _rows.size():
		if not _rows[i].get("known", true):
			continue
		var q := _cells[i].position + Vector2(76, h - 14)
		var f := UiTheme.title_font
		var sz := 29 if i == _focus else 25
		c.draw_string_outline(f, q, _rows[i].text, UiTheme.LEFT, -1, sz, 9, Color(0.13, 0.075, 0.07, 0.92))
		c.draw_string(f, q, _rows[i].text, UiTheme.LEFT, -1, sz, UiTheme.GOLD if i == _focus else UiTheme.LIGHT)
	# Raty pend à sa corde, au niveau choisi.
	var bob := sin(_time * 3.0) * 3.0
	UiTheme.stick(c, "raty", Vector2(p.position.x + 41, _cells[_focus].get_center().y + bob - 26.0 * exp(-_since * 8.0)), 74.0, Color.WHITE, sin(_time * 2.0) * 0.08)


## Une feuille se soulève et bascule autour de la reliure.
func _paint_flip(c: CanvasItem, k: float) -> void:
	k = k * k * (3.0 - 2.0 * k)
	if _way < 0:
		k = 1.0 - k
	var hinge := BOOK.position.x + BOOK.size.x * 0.5
	var top := BOOK.position.y + BOOK.size.y * 0.118
	var bottom := BOOK.position.y + BOOK.size.y * 0.905
	var w := BOOK.size.x * 0.442
	const N := 12
	var prev := Vector2(hinge, 0)
	for i in N:
		var s := (i + 1.0) / N
		# Le bord libre traîne derrière la base : la feuille se courbe.
		var a := PI * clampf(k * 1.25 - 0.25 * s, 0.0, 1.0)
		var q := Vector2(hinge + cos(a) * w * s, -sin(a) * 86.0 * s)
		var u0 := 0.52 + 0.42 * i / N
		var u1 := 0.52 + 0.42 * s
		var v := 0.72 + 0.30 * absf(cos(a)) - (0.10 if a > PI * 0.5 else 0.0)
		var col := Color(v, v * 0.985, v * 0.95)
		c.draw_polygon(PackedVector2Array([Vector2(prev.x, top + prev.y), Vector2(q.x, top + q.y), Vector2(q.x, bottom + q.y * 0.5), Vector2(prev.x, bottom + prev.y * 0.5)]),
			PackedColorArray([col, col, col, col]), PackedVector2Array([Vector2(u0, 0.16), Vector2(u1, 0.16), Vector2(u1, 0.84), Vector2(u0, 0.84)]), UiTheme.art("livre_pages"))
		prev = q
	c.draw_line(Vector2(prev.x, top + prev.y), Vector2(prev.x, bottom + prev.y * 0.5), UiTheme.INK, 3.0)
