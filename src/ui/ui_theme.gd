class_name UiTheme
extends RefCounted
## Couleurs, polices et outils de dessin communs. INK/RUST/DIM sur le papier, LIGHT/GOLD sur l'image du jeu.

const INK := Color(0.20, 0.125, 0.11)
const DIM := Color(0.44, 0.34, 0.27)
const RUST := Color(0.66, 0.25, 0.13)
const MOSS := Color(0.29, 0.42, 0.16)
const LIGHT := Color(0.98, 0.94, 0.84)
const GOLD := Color(1.0, 0.82, 0.42)
const LINE := Color(0.20, 0.125, 0.11)
const BAD := Color(0.98, 0.50, 0.38)
const GOOD := Color(0.76, 0.90, 0.52)
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

static var title_font: Font
static var text_font: Font
static var bold_font: Font
## L'écriture de Raty.
static var hand_font: Font
static var _theme: Theme
static var _tex := {}
static var _keys := {}


static func box(bg: Color, border: Color, w := 2, r := 6, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	title_font = load("res://assets/fonts/titre.woff2")
	text_font = load("res://assets/fonts/texte.woff2")
	bold_font = load("res://assets/fonts/texte_gras.woff2")
	hand_font = load("res://assets/fonts/main.woff2")
	var t := Theme.new()
	t.default_font = text_font
	t.default_font_size = 22
	_theme = t
	return t


## Illustration du carnet (assets/ui, dessinées par tools/illustrations.py). Null si elle n'existe pas.
static func art(id: String) -> Texture2D:
	if not _tex.has(id):
		var path := "res://assets/ui/%s.webp" % id
		if not ResourceLoader.exists(path):
			push_warning("Illustration manquante : " + id)
		_tex[id] = load(path) if ResourceLoader.exists(path) else null
	return _tex[id]


## Texte sur une ligne. `p` est la position de la ligne de base. Réduit la taille si `w` est dépassé.
static func write(c: CanvasItem, f: Font, p: Vector2, s: String, sz: int, col: Color, align := LEFT, w := -1.0) -> void:
	if w > 0.0:
		var need := f.get_string_size(s, LEFT, -1, sz).x
		if need > w:
			sz = maxi(11, floori(sz * w / need))
	c.draw_string(f, p, s, align, w, sz, col)


## Texte sur plusieurs lignes à partir du haut `p`. Renvoie la hauteur occupée.
static func wrap(c: CanvasItem, f: Font, p: Vector2, s: String, sz: int, col: Color, w: float, align := LEFT) -> float:
	if s == "":
		return 0.0
	c.draw_multiline_string(f, p + Vector2(0, f.get_ascent(sz)), s, align, w, sz, -1, col)
	return f.get_multiline_string_size(s, align, w, sz).y


## Illustration centrée, tournée et mise à l'échelle.
static func stick(c: CanvasItem, id: String, center: Vector2, size: float, mod := Color.WHITE, angle := 0.0, squash := Vector2.ONE) -> void:
	var t := art(id)
	if t == null:
		return
	c.draw_set_transform(center, angle, squash)
	var s := t.get_size() / maxf(t.get_width(), t.get_height()) * size
	c.draw_texture_rect(t, Rect2(-s * 0.5, s), false, mod)
	c.draw_set_transform(Vector2.ZERO)


## Touche de clavier ou bouton de manette. Renvoie la largeur dessinée.
static func key(c: CanvasItem, p: Vector2, s: String, sz := 18) -> float:
	var pad := Controls.pad and s.length() <= 2
	var w := maxf(bold_font.get_string_size(s, LEFT, -1, sz).x + 16.0, sz + 12.0)
	var r := Rect2(p - Vector2(0, sz + 1), Vector2(w, sz + 11))
	if not _keys.has(pad):
		_keys[pad] = [box(Color(0.25, 0.15, 0.12), INK, 0, 20 if pad else 6, 0), box(Color(0.985, 0.93, 0.79), INK, 2, 20 if pad else 6, 0)]
	c.draw_style_box(_keys[pad][0], Rect2(r.position + Vector2(0, 3), r.size))
	c.draw_style_box(_keys[pad][1], r)
	c.draw_string(bold_font, p + Vector2(0, 0), s, CENTER, w, sz, INK)
	return w


## Bande de papier déchirée : les bouts gardent leur forme, le milieu s'étire.
static func paper(c: CanvasItem, r: Rect2, mod := Color.WHITE) -> void:
	var t := art("etiquette")
	var e := r.size.y * 0.5
	var x := 0.0
	for p: Array in [[0.0, 45.0, e], [45.0, 510.0, r.size.x - e * 2.0], [555.0, 45.0, e]]:
		c.draw_texture_rect_region(t, Rect2(r.position + Vector2(x, 0), Vector2(p[2], r.size.y)), Rect2(p[0], 0, p[1], 90), mod)
		x += p[2]


## Assombrit une couleur vive pour qu'elle reste lisible sur le papier.
static func on_paper(c: Color) -> Color:
	var l := c.get_luminance()
	return c.darkened(clampf((l - 0.22) * 0.95, 0.0, 0.7))


static func num(v: int) -> String:
	var s := str(absi(v))
	var o := ""
	while s.length() > 3:
		o = " " + s.right(3) + o
		s = s.left(-3)
	return ("-" if v < 0 else "") + s + o
