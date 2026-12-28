class_name UiTheme
extends RefCounted
## Thème unique : bois sombre, parchemin, cuivre.

const INK := Color(0.93, 0.87, 0.74)
const DIM := Color(0.66, 0.59, 0.49)
const GOLD := Color(1.0, 0.77, 0.34)
const PANEL := Color(0.085, 0.062, 0.050, 0.95)
const LINE := Color(0.42, 0.29, 0.17)
const BAD := Color(0.95, 0.45, 0.35)
const GOOD := Color(0.62, 0.88, 0.48)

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
	t.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 2, 8, 26))
	for c: String in ["Button"]:
		t.set_stylebox("normal", c, box(Color(0.15, 0.108, 0.082), Color(0.27, 0.19, 0.125), 1, 5, 11))
		t.set_stylebox("hover", c, box(Color(0.21, 0.150, 0.108), LINE, 1, 5, 11))
		t.set_stylebox("pressed", c, box(Color(0.30, 0.20, 0.11), GOLD, 2, 5, 11))
		t.set_stylebox("disabled", c, box(Color(0.10, 0.075, 0.062), Color(0.18, 0.135, 0.10), 1, 5, 11))
		var f := box(Color(0.34, 0.215, 0.10), GOLD, 2, 5, 11)
		t.set_stylebox("focus", c, f)
		t.set_color("font_color", c, INK)
		t.set_color("font_hover_color", c, INK)
		t.set_color("font_focus_color", c, Color(1, 0.95, 0.82))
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
