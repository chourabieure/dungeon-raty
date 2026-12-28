class_name UiTheme
extends RefCounted
## Thème unique : page de carnet, papier crème et encre brune. LIGHT/GOLD servent au HUD, posé sur l'image.

const INK := Color(0.20, 0.125, 0.11)
const DIM := Color(0.48, 0.39, 0.33)
const RUST := Color(0.68, 0.29, 0.15)
const LIGHT := Color(0.98, 0.94, 0.84)
const GOLD := Color(1.0, 0.82, 0.42)
const PANEL := Color(0.945, 0.895, 0.775, 0.985)
const LINE := Color(0.20, 0.125, 0.11)
const BAD := Color(0.98, 0.50, 0.38)
const GOOD := Color(0.76, 0.90, 0.52)

static var title_font: Font
static var text_font: Font
static var bold_font: Font
static var _theme: Theme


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
	var t := Theme.new()
	t.default_font = text_font
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 3, 3, 28))
	for c: String in ["Button"]:
		t.set_stylebox("normal", c, box(Color(0.90, 0.835, 0.695), Color(0.62, 0.52, 0.42), 1, 3, 11))
		t.set_stylebox("hover", c, box(Color(0.965, 0.90, 0.74), LINE, 2, 3, 11))
		t.set_stylebox("pressed", c, box(Color(0.95, 0.76, 0.48), LINE, 2, 3, 11))
		t.set_stylebox("disabled", c, box(Color(0.90, 0.85, 0.74), Color(0.75, 0.67, 0.56), 1, 3, 11))
		var f := box(Color(0.98, 0.82, 0.54), LINE, 3, 3, 11)
		t.set_stylebox("focus", c, f)
		t.set_color("font_color", c, INK)
		t.set_color("font_hover_color", c, INK)
		t.set_color("font_focus_color", c, INK)
		t.set_color("font_disabled_color", c, DIM)
	_theme = t
	return t


static func label(text: String, size := 22, color := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l


## Assombrit une couleur vive pour qu'elle reste lisible sur le papier.
static func on_paper(c: Color) -> Color:
	var l := c.get_luminance()
	return c.darkened(clampf((l - 0.22) * 0.95, 0.0, 0.7))
