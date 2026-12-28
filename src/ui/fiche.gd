class_name Fiche
extends RefCounted
## Page de droite du carnet : l'illustration, puis des blocs empilés. Toutes les clés sont facultatives :
##   title, kicker, art, known, note (écrit à la main), body, stamp [texte, couleur]
##   stats [{icon?, label, value, color?}], needs [{icon, have?, need, known?}], needs_title
##   strip {title, items: [{icon, known, n?}]}, ladder [[nom, prix, couleur]…], scale {price, ok?, non?}, tally (nombre), keys [[action, libellé]…]
##   verb : texte du bouton (si la ligne a une action), why : raison affichée quand l'action est impossible.


const KEY_NAMES := {"Space": "Espace", "Shift": "Maj"}


## Dessine et renvoie le rectangle du bouton d'action (vide s'il n'y en a pas).
static func paint(c: CanvasItem, r: Rect2, row: Dictionary, common: Dictionary, a: Dictionary) -> Rect2:
	var f: Dictionary = common.duplicate()
	f.merge(row.get("fiche", {}), true)
	var known: bool = f.get("known", row.get("known", true))
	var x := r.position.x
	var w := r.size.x
	var y := r.position.y
	var has_button: bool = row.has("act") and f.has("verb")
	var end := r.end.y - (62.0 if has_button else 0.0)
	var art: String = f.get("art", row.get("icon", ""))
	if art:
		var h: float = f.get("art_size", 216.0)
		var m := Vector2(r.get_center().x, y + h * 0.5 - 2.0)
		var pop: float = 1.0 + 0.22 * exp(-a.since * 8.0) * cos(a.since * 22.0) if a.since < 1.0 else 1.0
		c.draw_set_transform(m, 0.0, Vector2(1.0, 0.94))
		c.draw_circle(Vector2.ZERO, h * 0.53, Color(0.60, 0.40, 0.20, 0.13))
		c.draw_circle(Vector2(4, 5), h * 0.45, Color(0.60, 0.40, 0.20, 0.10))
		c.draw_set_transform(Vector2.ZERO)
		if known:
			UiTheme.stick(c, art, m + Vector2(0, sin(a.t * 1.8) * 3.0), h * 1.04 * pop, Color.WHITE, sin(a.t * 1.1) * 0.025)
		else:
			UiTheme.stick(c, BookMenu.silhouette(art), m, h * 0.98 * pop)
			c.draw_string_outline(UiTheme.title_font, m + Vector2(-60, 34), "?", UiTheme.CENTER, 120, 96, 14, Color(0.36, 0.255, 0.20))
			c.draw_string(UiTheme.title_font, m + Vector2(-60, 34), "?", UiTheme.CENTER, 120, 96, Color(0.96, 0.89, 0.72))
		if f.has("stamp") and known:
			_stamp(c, Vector2(x + 92, y + 40), f.stamp[0], f.stamp[1], a.since)
		y += h + 14.0
	# Titre et surtitre.
	var title: String = f.get("title", row.get("text", ""))
	if not known:
		title = f.get("unknown", "Pas encore découvert")
	if title:
		UiTheme.write(c, UiTheme.title_font, Vector2(x, y + 32), title, 42, UiTheme.INK, UiTheme.LEFT, w)
		y += 42.0
	if f.has("kicker"):
		UiTheme.write(c, UiTheme.bold_font, Vector2(x, y + 20), f.kicker, 21, f.get("kicker_color", UiTheme.RUST) if known else UiTheme.DIM, UiTheme.LEFT, w)
		y += 30.0
	if f.has("tally") and known:
		y += _tally(c, Vector2(x, y + 4), f.tally, w)
	if known and f.has("body"):
		y += UiTheme.wrap(c, UiTheme.text_font, Vector2(x, y + 2), f.body, 23, UiTheme.INK, w) + 8.0
	var note: String = f.get("note", row.get("desc", "")) if known else f.get("hint", "")
	if note:
		y += UiTheme.wrap(c, UiTheme.hand_font, Vector2(x, y + 2), note, 26, Color(0.34, 0.24, 0.20), w) + 12.0
	if known or f.get("always", false):
		if f.has("stats"):
			y = _stats(c, x, y, w, f.stats)
		if f.has("scale"):
			y = _scale(c, x, y, w, f.scale)
		if f.has("ladder"):
			y = _ladder(c, x, y, w, f.ladder)
		if f.has("strip"):
			for s: Dictionary in (f.strip if f.strip is Array else [f.strip]):
				y = _strip(c, x, y, w, s)
		if f.has("keys"):
			y = _keys(c, x, y, w, f.keys)
		if f.has("needs"):
			# Les ingrédients se posent en bas de page, juste au-dessus du bouton.
			_needs(c, x, minf(maxf(y, end - 124.0), end - 116.0), w, f)
	if not has_button:
		return Rect2()
	return _action(c, Rect2(x + 36, r.end.y - 54, w - 72, 56), row, f, a)


static func _action(c: CanvasItem, b: Rect2, row: Dictionary, f: Dictionary, a: Dictionary) -> Rect2:
	var off: bool = row.get("off", false)
	if off:
		var s: String = f.get("why", "Pas maintenant")
		var dx: float = sin(a.deny * 60.0) * 7.0 * (1.0 - a.deny / 0.35) if a.deny < 0.35 else 0.0
		UiTheme.write(c, UiTheme.hand_font, Vector2(b.position.x + dx, b.position.y + 38), s, 28, UiTheme.RUST, UiTheme.CENTER, b.size.x)
		return Rect2()
	var k: float = 1.0 - 0.05 * exp(-a.press * 12.0) + 0.008 * sin(a.t * 4.0)
	c.draw_set_transform(b.get_center(), 0.0, Vector2(k, k))
	var r := Rect2(-b.size * 0.5, b.size)
	c.draw_style_box(UiTheme.box(Color(0.23, 0.13, 0.10), UiTheme.INK, 0, 10, 0), Rect2(r.position + Vector2(0, 5), r.size))
	c.draw_style_box(UiTheme.box(Color(0.71, 0.27, 0.15), UiTheme.INK, 3, 10, 0), r)
	c.draw_line(r.position + Vector2(12, 7), r.position + Vector2(r.size.x - 12, 7), Color(1, 0.85, 0.6, 0.35), 3.0)
	var verb: String = row.confirm if a.sure else f.verb
	var g := "A" if Controls.pad else "Entrée"
	var tw := UiTheme.bold_font.get_string_size(verb, UiTheme.LEFT, -1, 27).x
	var gw := maxf(UiTheme.bold_font.get_string_size(g, UiTheme.LEFT, -1, 18).x + 16.0, 30.0)
	var x := -(tw + gw + 14.0) * 0.5
	UiTheme.key(c, Vector2(x, 6), g, 18)
	c.draw_string(UiTheme.bold_font, Vector2(x + gw + 14.0, 9), verb, UiTheme.LEFT, -1, 27, UiTheme.LIGHT)
	c.draw_set_transform(Vector2.ZERO)
	return b


static func _stamp(c: CanvasItem, p: Vector2, s: String, col: Color, since: float, back := Color.TRANSPARENT) -> void:
	var k := 1.0 + 0.9 * maxf(0.0, 1.0 - since * 7.0)
	c.draw_set_transform(p, -0.20, Vector2(k, k))
	var w := UiTheme.title_font.get_string_size(s, UiTheme.LEFT, -1, 27).x + 26.0
	var ink := Color(col, 0.88 * minf(1.0, since * 7.0))
	if back.a > 0.0:
		c.draw_rect(Rect2(-w * 0.5 - 5, -26, w + 10, 52), back)
	c.draw_rect(Rect2(-w * 0.5, -21, w, 42), ink, false, 3.5)
	c.draw_rect(Rect2(-w * 0.5 + 6, -15, w - 12, 30), ink, false, 1.5)
	c.draw_string(UiTheme.title_font, Vector2(-w * 0.5, 9), s, UiTheme.CENTER, w, 27, ink)
	c.draw_set_transform(Vector2.ZERO)


## Médaillon de qualité : la meilleure version jamais forgée.
static func medal(c: CanvasItem, p: Vector2, quality: int, r := 8.0) -> void:
	c.draw_circle(p, r + 2.5, UiTheme.INK)
	c.draw_circle(p, r, Db.QUALITIES[quality].color)
	c.draw_circle(p - Vector2(r, r) * 0.3, r * 0.32, Color(1, 1, 1, 0.75))


static func _stats(c: CanvasItem, x: float, y: float, w: float, stats: Array) -> float:
	for s: Dictionary in stats:
		var tx := x
		if s.has("icon"):
			UiTheme.stick(c, s.icon, Vector2(x + 17, y + 17), 36.0)
			tx += 44.0
		var v := str(s.value)
		var vw := minf(UiTheme.bold_font.get_string_size(v, UiTheme.LEFT, -1, 24).x, w * 0.62)
		var lw := UiTheme.text_font.get_string_size(s.label, UiTheme.LEFT, -1, 23).x
		c.draw_string(UiTheme.text_font, Vector2(tx, y + 25), s.label, UiTheme.LEFT, -1, 23, UiTheme.DIM)
		for q in range(int(tx + lw + 10), int(x + w - vw - 8), 9):
			c.draw_circle(Vector2(q, y + 23), 1.2, Color(UiTheme.DIM, 0.55))
		UiTheme.write(c, UiTheme.bold_font, Vector2(x + w - vw, y + 25), v, 24, s.get("color", UiTheme.INK), UiTheme.LEFT, vw + 1.0)
		y += 38.0
	return y + 6.0


static func _label(c: CanvasItem, x: float, y: float, s: String) -> float:
	c.draw_string(UiTheme.bold_font, Vector2(x, y + 19), s, UiTheme.LEFT, -1, 20, UiTheme.DIM)
	return y + 27.0


static func _needs(c: CanvasItem, x: float, y: float, w: float, f: Dictionary) -> void:
	y = _label(c, x, y, f.get("needs_title", "Il faut"))
	var n: int = f.needs.size()
	var s := minf(86.0, w / n)
	for i in n:
		var d: Dictionary = f.needs[i]
		var m := Vector2(x + (s + 62.0 if n <= 3 else s + 20.0) * i + s * 0.5, y + 42)
		UiTheme.stick(c, "case", m, s)
		UiTheme.stick(c, d.icon if d.get("known", true) else BookMenu.silhouette(d.icon), m, s * 0.84)
		var ok: bool = not d.has("have") or d.have >= d.need
		var t: String = UiTheme.num(d.need) if d.icon == "piece" else ("%d/%d" % [d.have, d.need] if d.has("have") else "×%d" % d.need)
		var p := m + Vector2(s * 0.5 + 6, 9)
		c.draw_string(UiTheme.bold_font, p, t, UiTheme.LEFT, -1, 25, UiTheme.MOSS if ok else UiTheme.RUST)


static func _strip(c: CanvasItem, x: float, y: float, _w: float, s: Dictionary) -> float:
	y = _label(c, x, y, s.title)
	var size_: float = s.get("size", 74.0)
	var i := 0
	for d: Dictionary in s.items:
		var m := Vector2(x + size_ * 0.5 + i * (size_ + 8.0), y + size_ * 0.5)
		UiTheme.stick(c, "case", m, size_)
		UiTheme.stick(c, d.icon if d.get("known", true) else BookMenu.silhouette(d.icon), m, size_ * 0.84)
		if d.get("n", 0) > 0:
			BookMenu._count(c, m + Vector2(size_ * 0.45, size_ * 0.42), d.n, 20)
		i += 1
	if s.items.is_empty():
		c.draw_string(UiTheme.hand_font, Vector2(x, y + 30), s.get("empty", "Rien."), UiTheme.LEFT, -1, 25, UiTheme.DIM)
		return y + 46.0
	return y + size_ + 10.0


## Prix selon la qualité.
static func _ladder(c: CanvasItem, x: float, y: float, w: float, l: Array) -> float:
	y = _label(c, x, y, "Prix estimé selon la qualité")
	var s := w / l.size()
	for i in l.size():
		var h := 12.0 + 9.0 * i
		var b := Rect2(x + i * s + 4, y + 50 - h, s - 8, h)
		c.draw_rect(b, l[i][2] if l[i][3] else Color(0.72, 0.60, 0.44, 0.55))
		c.draw_rect(b, UiTheme.INK, false, 2.5)
		UiTheme.write(c, UiTheme.bold_font, Vector2(b.position.x - 3, y + 71), l[i][0], 17, UiTheme.INK if l[i][3] else UiTheme.DIM, UiTheme.CENTER, s - 2)
		UiTheme.write(c, UiTheme.bold_font, Vector2(b.position.x - 3, y + 92), UiTheme.num(l[i][1]), 21, UiTheme.RUST, UiTheme.CENTER, s - 2)
	return y + 104.0


## Réglette de prix : ce qui s'est vendu, ce qui a été refusé, le prix du jour.
static func _scale(c: CanvasItem, x: float, y: float, w: float, d: Dictionary) -> float:
	var marks := [d.price, d.get("ok", d.price), d.get("non", d.price)]
	var lo: float = marks.min() * 0.75
	var hi: float = marks.max() * 1.25
	var at := func(v: float) -> float: return x + 24.0 + (w - 48.0) * (v - lo) / maxf(1.0, hi - lo)
	y += 78.0
	if d.has("ok"):
		c.draw_rect(Rect2(x + 24, y - 6, at.call(d.ok) - x - 24, 12), Color(0.55, 0.66, 0.30, 0.65))
	if d.has("non"):
		c.draw_rect(Rect2(at.call(d.non), y - 6, x + w - 24 - at.call(d.non), 12), Color(0.80, 0.33, 0.22, 0.6))
	c.draw_line(Vector2(x + 24, y), Vector2(x + w - 24, y), UiTheme.INK, 3.0)
	for i in 21:
		var q := x + 24.0 + (w - 48.0) * i / 20.0
		c.draw_line(Vector2(q, y), Vector2(q, y + (14 if i % 5 == 0 else 8)), UiTheme.INK, 2.0)
	for m: Array in [["ok", "vendu", UiTheme.MOSS], ["non", "refusé", UiTheme.RUST]]:
		if d.has(m[0]):
			var q: float = at.call(d[m[0]])
			c.draw_line(Vector2(q, y - 12), Vector2(q, y + 22), m[2], 5.0)
			c.draw_string(UiTheme.hand_font, Vector2(q - 70, y + 46), "%s %s" % [m[1], UiTheme.num(d[m[0]])], UiTheme.CENTER, 140, 24, m[2])
	# L'étiquette du jour glisse sur la réglette.
	var px: float = at.call(d.price)
	c.draw_colored_polygon(PackedVector2Array([Vector2(px, y - 8), Vector2(px - 12, y - 26), Vector2(px + 12, y - 26)]), UiTheme.INK)
	var s := UiTheme.num(d.price)
	var tw := UiTheme.bold_font.get_string_size(s, UiTheme.LEFT, -1, 32).x + 62.0
	var b := Rect2(clampf(px - tw * 0.5, x, x + w - tw), y - 74, tw, 50)
	c.draw_style_box(UiTheme.box(Color(0.99, 0.94, 0.80), UiTheme.INK, 3, 8, 0), b)
	UiTheme.stick(c, "piece", b.position + Vector2(27, 25), 36.0)
	c.draw_string(UiTheme.bold_font, b.position + Vector2(50, 36), s, UiTheme.LEFT, -1, 32, UiTheme.INK)
	return y + 64.0


## Bâtons de comptage, par paquets de cinq.
static func _tally(c: CanvasItem, p: Vector2, n: int, w: float) -> float:
	var most := int((w - 90.0) / 62.0) * 5
	var x := p.x
	for i in mini(n, most):
		var k := i % 5
		var j := sin(i * 7.3) * 2.0
		if k < 4:
			c.draw_line(Vector2(x + k * 11 + j, p.y + 3), Vector2(x + k * 11 - j * 0.5, p.y + 27), UiTheme.INK, 3.5, true)
		else:
			c.draw_line(Vector2(x - 7, p.y + 22 + j), Vector2(x + 42, p.y + 7), UiTheme.RUST, 3.5, true)
			x += 62.0
	if n > most:
		c.draw_string(UiTheme.hand_font, Vector2(x + 4, p.y + 25), "+%d" % (n - most), UiTheme.LEFT, -1, 25, UiTheme.INK)
	return 38.0


static func _keys(c: CanvasItem, x: float, y: float, w: float, keys: Array) -> float:
	for i in keys.size():
		var col := i % 2
		var p := Vector2(x + col * w * 0.52, y + (i / 2) * 38.0 + 22)
		var kw := UiTheme.key(c, p, KEY_NAMES.get(Controls.glyph(keys[i][0]), Controls.glyph(keys[i][0])), 17)
		UiTheme.write(c, UiTheme.text_font, p + Vector2(maxf(kw, 64.0) + 8.0, 0), keys[i][1], 21, UiTheme.INK, UiTheme.LEFT, w * 0.48 - maxf(kw, 64.0) - 10.0)
	return y + ceilf(keys.size() / 2.0) * 38.0 + 8.0
