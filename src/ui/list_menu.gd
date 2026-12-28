class_name ListMenu
extends Control
## Socle de tous les menus : contenu, sélection, clavier / souris / manette. Le dessin est dans BookMenu et TitleMenu.
## `build` est un Callable(tab:int) -> {title, subtitle, rows, layout, cols, count, fiche}. Une ligne :
##   {text, right?, color?, desc?, off?, why?, act?: Callable, adjust?: Callable(int), confirm?: String,
##    icon?, known?, n?, tag?, pips?, gauge?, fiche?}. `fiche` est décrite dans fiche.gd.
## Ligne de texte à taper : edit: Callable(String), value: String, max?, keys? (caractères permis). Clavier et Ctrl+V partout ;
## à la manette, gauche/droite choisit la case et haut/bas fait défiler les caractères de `keys`.
## act() renvoie "close" pour fermer ; sinon le menu se reconstruit.

signal closed

const BASE := Vector2(1600, 900)
const REPEAT_FIRST := 0.34
const REPEAT := 0.085

var build: Callable
## Chaînes, ou dictionnaires {text, icon?, color?}.
var tabs: Array = []
var tab := 0
var closable := true
## Action de jeu qui referme aussi ce menu (la touche du sac referme le sac).
var toggle := ""

var _rows: Array = []
var _data := {}
var _focus := 0
var _page := 0
var _time := 0.0
## Depuis le dernier changement de sélection, d'onglet et de validation refusée : pilotent les animations.
var _since := 0.0
var _press := 9.0
var _deny := 9.0
var _sure := -1
var _closing := false
var _dir := Vector2i.ZERO
var _hold := 0.0
## Une direction déjà tenue à l'ouverture (on marchait) ne compte pas.
var _armed := false
## Saisie en cours sur la ligne choisie, et case visée à la manette.
var typing := false
var _caret := 0


func _ready() -> void:
	add_to_group("menu_ouvert")
	theme = UiTheme.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = PROCESS_MODE_ALWAYS
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	refresh()


func refresh() -> void:
	_data = build.call(tab)
	_rows = _data.rows
	_focus = clampi(_focus, 0, maxi(0, _rows.size() - 1))
	_page = _focus / per_page()
	queue_redraw()


func cols() -> int:
	return maxi(1, _data.get("cols", 1))


## Nombre de lignes par page de carnet.
func per_page() -> int:
	return 999


func pages() -> int:
	return maxi(1, ceili(_rows.size() / float(per_page())))


func row() -> Dictionary:
	return _rows[_focus] if _focus < _rows.size() else {}


func origin() -> Vector2:
	return ((size - BASE) * 0.5).round()


func select(i: int) -> void:
	i = clampi(i, 0, maxi(0, _rows.size() - 1))
	if i == _focus:
		return
	_focus = i
	typing = false
	_since = 0.0
	_sure = -1
	Sfx.ui("clic", -16.0)
	var p := i / per_page()
	if p != _page:
		_turned(p - _page)
		_page = p


## Crochet pour l'animation de page.
func _turned(_way: int) -> void:
	pass


func _activate(r: Dictionary) -> void:
	if r.is_empty():
		return
	if r.has("edit"):
		typing = not typing
		_caret = maxi(0, r.value.length() - 1)
		_press = 0.0
		Sfx.ui("clic", -8.0)
		return
	if r.get("off", false):
		_deny = 0.0
		Sfx.ui("tinte", -16.0, 0.6)
		return
	if not r.has("act"):
		if r.has("adjust"):
			_adjust(r, 1)
		return
	if r.has("confirm") and _sure != _focus:
		_sure = _focus
		Sfx.ui("tinte", -14.0, 0.8)
		return
	_sure = -1
	_press = 0.0
	Sfx.ui("clic", -6.0)
	var res: Variant = r.act.call()
	if res is String and res == "close":
		close()
	elif is_inside_tree() and not _closing:
		refresh()


func _adjust(r: Dictionary, dir: int) -> void:
	r.adjust.call(dir)
	_press = 0.0
	Sfx.ui("clic", -12.0)
	refresh()


func _switch(i: int) -> void:
	i = posmod(i, tabs.size())
	if i == tab:
		return
	var way := 1 if i > tab else -1
	tab = i
	_focus = 0
	_page = 0
	_since = 0.0
	_sure = -1
	refresh()
	_turned(way)


func close() -> void:
	if _closing:
		return
	_closing = true
	set_process_input(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	_leave()
	closed.emit()


## Disparition. Le jeu a déjà repris la main.
func _leave() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	_time += delta
	_since += delta
	_press += delta
	_deny += delta
	if _closing or not visible:
		return
	_navigate(delta)
	queue_redraw()


## Croix, stick et flèches, avec répétition. Lu par état plutôt que par événement : un stick envoie des dizaines d'événements.
func _navigate(delta: float) -> void:
	var d := Vector2i(int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left")), int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up")))
	if d.x and d.y:
		d.x = 0
	if d == Vector2i.ZERO:
		_armed = true
		_dir = d
		return
	if not _armed:
		return
	if d != _dir:
		_dir = d
		_hold = REPEAT_FIRST
		move(d)
		return
	_hold -= delta
	if _hold <= 0.0:
		_hold += REPEAT
		move(d)


func move(d: Vector2i) -> void:
	if _rows.is_empty():
		return
	if typing and row().has("edit"):
		_dial(d)
		return
	var c := cols()
	if d.x:
		if row().has("adjust"):
			_adjust(row(), d.x)
		elif c > 1:
			var x := _focus % c + d.x
			if x >= 0 and x < c and _focus + d.x < _rows.size():
				select(_focus + d.x)
			elif pages() > 1 and _page + d.x >= 0 and _page + d.x < pages():
				# Au bord de la grille, on passe à la page suivante sur la même rangée.
				var line := (_focus % per_page()) / c
				select((_page + d.x) * per_page() + line * c + (0 if d.x > 0 else c - 1))
		return
	var n := _focus + d.y * c
	if n >= 0 and n < _rows.size():
		select(n)
	elif c == 1:
		select(posmod(n, _rows.size()))
	elif d.y > 0 and _focus / c < (_rows.size() - 1) / c:
		select(_rows.size() - 1)


## Saisie à la manette : une case à la fois, comme un cadenas.
func _dial(d: Vector2i) -> void:
	var r := row()
	var s: String = r.value
	var set_: String = r.get("keys", "abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")
	if d.x > 0 and _caret >= s.length() - 1 and s.length() < r.get("max", 24):
		_set_text(s + set_[0])
		_caret = s.length()
	elif d.x < 0 and _caret == s.length() - 1 and s.length() > 0:
		_set_text(s.left(-1))
		_caret = maxi(0, s.length() - 2)
	elif d.x:
		_caret = clampi(_caret + d.x, 0, maxi(0, s.length() - 1))
	elif s == "":
		_set_text(set_[0])
	else:
		_set_text(s.left(_caret) + set_[posmod(set_.find(s[_caret]) + d.y, set_.length())] + s.substr(_caret + 1))


func _set_text(s: String) -> void:
	var r := row()
	var set_: String = r.get("keys", "")
	var out := ""
	for ch in s:
		if ch.unicode_at(0) >= 32 and (set_ == "" or ch in set_):
			out += ch
	r.edit.call(out.left(r.get("max", 24)))
	Sfx.ui("clic", -18.0, 1.2)
	refresh()


## Renvoie true si la touche a servi à écrire.
func _type(e: InputEventKey) -> bool:
	var s: String = row().value
	if e.is_command_or_control_pressed():
		if e.keycode == KEY_V:
			_set_text(s + DisplayServer.clipboard_get().strip_edges())
			return true
		return false
	match e.keycode:
		KEY_BACKSPACE:
			_set_text(s.left(-1))
			return true
		KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB:
			typing = false
			return true
		KEY_UP, KEY_DOWN:
			typing = false
			return false
	if e.unicode >= 32:
		_set_text(s + char(e.unicode))
		_caret = maxi(0, row().value.length() - 1)
	return true


func _input(e: InputEvent) -> void:
	if _closing or not visible:
		return
	if e is InputEventKey and e.pressed and row().has("edit"):
		# Taper écrit directement, sans valider d'abord ; seules les touches de navigation gardent leur rôle.
		if not typing and e.unicode > 32 and not e.is_command_or_control_pressed():
			typing = true
		if (typing or (e.keycode == KEY_V and e.is_command_or_control_pressed())) and _type(e):
			get_viewport().set_input_as_handled()
			return
	if typing and e.is_action_pressed("ui_cancel"):
		typing = false
		get_viewport().set_input_as_handled()
		return
	var used := true
	if tabs.size() > 1 and e.is_action_pressed("tab_prev"):
		_switch(tab - 1)
	elif tabs.size() > 1 and e.is_action_pressed("tab_next"):
		_switch(tab + 1)
	elif e is InputEventKey and e.pressed and not e.echo and tabs.size() > 1 and e.physical_keycode >= KEY_1 and e.physical_keycode < KEY_1 + tabs.size():
		_switch(e.physical_keycode - KEY_1)
	elif closable and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause") or (toggle and e.is_action_pressed(toggle))):
		close()
	elif e.is_action_pressed("ui_accept"):
		_activate(row())
	else:
		used = false
	if used and is_inside_tree():
		get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if _closing:
		return
	if e is InputEventMouseMotion:
		var i := hit(e.position)
		if i >= 0:
			select(i)
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: click(e.position)
			MOUSE_BUTTON_WHEEL_UP: move(Vector2i(0, -1))
			MOUSE_BUTTON_WHEEL_DOWN: move(Vector2i(0, 1))


## Ligne sous la souris, ou -1.
func hit(_p: Vector2) -> int:
	return -1


func click(p: Vector2) -> void:
	var i := hit(p)
	if i < 0:
		return
	select(i)
	var r := row()
	if r.has("adjust") and not r.has("act"):
		_adjust(r, -1 if on_left_arrow(p) else 1)
	else:
		_activate(r)


func on_left_arrow(_p: Vector2) -> bool:
	return false


## Commandes utiles ici : [[touche, libellé]…]
func hints() -> Array:
	var p := Controls.pad
	var out := []
	var r := row()
	if r.has("edit"):
		out.append(["↕" if p else "Clavier", "Choisir" if p else "Écrire"])
		if p:
			out.append(["↔", "Case"])
		out.append(["A" if p else "Entrée", "Fini" if typing else "Modifier"])
	if r.has("act"):
		out.append(["A" if p else "Entrée", r.get("verb", "Valider")])
	if r.has("adjust"):
		out.append(["‹ ›", "Régler"])
	if tabs.size() > 1:
		out.append(["LB RB" if p else "1-%d" % tabs.size(), _data.get("tabs_hint", "Onglets")])
	if closable:
		out.append(["B" if p else "Échap", "Fermer"])
	return out


func draw_hints(c: CanvasItem, p: Vector2, align := UiTheme.CENTER) -> void:
	var h := hints()
	var f := UiTheme.bold_font
	var w := 0.0
	for x: Array in h:
		w += maxf(f.get_string_size(x[0], UiTheme.LEFT, -1, 17).x + 16.0, 29.0) + f.get_string_size(x[1], UiTheme.LEFT, -1, 19).x + 38.0
	if align == UiTheme.CENTER:
		p.x -= (w - 28.0) * 0.5
	for x: Array in h:
		p.x += UiTheme.key(c, p, x[0], 17) + 10.0
		c.draw_string_outline(f, p, x[1], UiTheme.LEFT, -1, 19, 6, Color(UiTheme.INK, 0.9))
		c.draw_string(f, p, x[1], UiTheme.LEFT, -1, 19, UiTheme.LIGHT)
		p.x += f.get_string_size(x[1], UiTheme.LEFT, -1, 19).x + 28.0
