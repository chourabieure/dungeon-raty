class_name TitleMenu
extends ListMenu
## Écran titre : la forge derrière, le logo, quelques lignes au pinceau et Raty qui donne des conseils douteux.

const TIPS := [
	"Le rat, ça se mange. La queue, non.",
	"Si ça brille, tape dessus. Si ça grogne, aussi.",
	"Un bon prix, c'est un client qui râle mais qui paye.",
	"Garde une corde. Toujours une corde.",
	"Rincer la gelée trois fois. Sécher. Prier.",
	"La lame est prête quand elle est rouge cerise.",
	"Le squelette ? Pare-le. Il se démonte tout seul.",
]
const TIP_TIME := 7.0
const ROW_H := 58.0

var _shade: GradientTexture2D
var _cells: Array[Rect2] = []


func _ready() -> void:
	_shade = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.10, 0.05, 0.045, 0.93))
	g.set_color(1, Color(0.10, 0.05, 0.045, 0.0))
	g.add_point(0.42, Color(0.10, 0.05, 0.045, 0.72))
	_shade.gradient = g
	super()


func hit(p: Vector2) -> int:
	for i in _cells.size():
		if _cells[i].has_point(p):
			return i
	return -1


func _draw() -> void:
	var o := origin()
	var left := minf(o.x, 40.0)
	draw_texture_rect(_shade, Rect2(0, 0, size.x * 0.66, size.y), false)
	# Le logo tombe en place.
	var k := clampf(_time * 1.7, 0.0, 1.0)
	var drop := 1.0 - pow(1.0 - k, 3.0)
	var logo := UiTheme.art("titre")
	var lw := 690.0
	UiTheme.stick(self, "titre", Vector2(left + 86 + lw * 0.5, size.y * 0.5 - 232 - 420.0 * (1.0 - drop)), lw, Color.WHITE, sin(_time * 0.9) * 0.008, Vector2(1.0, 1.0 + 0.10 * exp(-maxf(0.0, _time - 0.6) * 7.0) * sin(_time * 24.0) * float(_time > 0.6)))
	var y := size.y * 0.5 - 232 + lw * logo.get_height() / logo.get_width() * 0.5 + 30.0
	_cells.clear()
	var f := UiTheme.title_font
	for i in _rows.size():
		var d: Dictionary = _rows[i]
		var on := i == _focus
		var slide := (1.0 - clampf((_time - 0.35 - i * 0.07) * 4.0, 0.0, 1.0)) * -380.0
		var r := Rect2(left + 100 + slide, y + i * ROW_H, 560, ROW_H)
		_cells.append(r)
		var label: String = d.confirm if on and _sure == i else d.text
		if on:
			var b := 1.0 - pow(1.0 - clampf(_since * 6.0, 0.0, 1.0), 3.0)
			draw_texture_rect_region(UiTheme.art("pinceau"), Rect2(r.position + Vector2(-10, 3), Vector2(r.size.x * b, ROW_H - 6)), Rect2(0, 0, 1000 * b, 120))
			draw_string(f, r.position + Vector2(26, 47), label, UiTheme.LEFT, -1, 42, UiTheme.INK if _sure != i else Color(0.62, 0.16, 0.08))
			if d.has("right"):
				draw_string(UiTheme.hand_font, r.position + Vector2(r.size.x - 220, 45), d.right, UiTheme.RIGHT, 180, 29, UiTheme.RUST)
		else:
			draw_string_outline(f, r.position + Vector2(12, 46), label, UiTheme.LEFT, -1, 38, 9, Color(0.13, 0.075, 0.07, 0.9))
			draw_string(f, r.position + Vector2(12, 46), label, UiTheme.LEFT, -1, 38, UiTheme.LIGHT)
	_raty()
	draw_hints(self, Vector2(left + 100, size.y - 28), UiTheme.LEFT)


func _raty() -> void:
	var up := 1.0 - pow(1.0 - clampf((_time - 0.5) * 1.8, 0.0, 1.0), 3.0)
	var hop := absf(sin(_time * 2.2)) * 7.0
	UiTheme.stick(self, "raty", Vector2(size.x - 230, size.y - 150 + 420.0 * (1.0 - up) - hop), 400.0, Color.WHITE, sin(_time * 1.1) * 0.045)
	var t := fmod(_time - 1.2, TIP_TIME)
	if _time < 1.2:
		return
	var tip: String = TIPS[int((_time - 1.2) / TIP_TIME) % TIPS.size()]
	var a := clampf(t * 6.0, 0.0, 1.0) * clampf((TIP_TIME - t) * 4.0, 0.0, 1.0)
	const W := 300.0
	var h := UiTheme.hand_font.get_multiline_string_size(tip, UiTheme.CENTER, W, 29).y
	var p := Vector2(size.x - 420 - W - 40, size.y - 330 - h)
	draw_set_transform(p + Vector2(W * 0.5, h), 0.0, Vector2.ONE * (0.7 + 0.3 * a))
	var b := Rect2(-W * 0.5 - 24, -h - 18, W + 48, h + 36)
	var paper := Color(0.985, 0.94, 0.81, a)
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5 - 40, 14), Vector2(W * 0.5 + 8, 6), Vector2(W * 0.5 + 58, 62)]), Color(UiTheme.INK, a))
	draw_style_box(UiTheme.box(paper, Color(UiTheme.INK, a), 4, 26, 0), b)
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5 - 30, 10), Vector2(W * 0.5 + 4, 4), Vector2(W * 0.5 + 46, 50)]), paper)
	UiTheme.wrap(self, UiTheme.hand_font, Vector2(-W * 0.5, -h), tip, 29, Color(UiTheme.INK, a), W, UiTheme.CENTER)
	draw_set_transform(Vector2.ZERO)
