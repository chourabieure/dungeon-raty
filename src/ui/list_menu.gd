class_name ListMenu
extends Control
## Menu générique clavier/souris/manette : titre, onglets, lignes, panneau de détail.
## `build` est un Callable(tab:int) -> {title, subtitle, rows, footer}. Une ligne :
##   {text, right?, color?, desc?, off?, act?: Callable, adjust?: Callable(int), keep?: bool}
## act() renvoie "close" pour fermer ; sinon le menu se reconstruit.

signal closed

var build: Callable
var tabs: Array = []
var tab := 0
var closable := true
var width := 620.0

var _title: Label
var _sub: Label
var _tabs: HBoxContainer
var _list: VBoxContainer
var _desc: Label
var _foot: Label
var _money: Label
var _rows: Array = []
var _focus := 0
var _panel: PanelContainer


func _ready() -> void:
	theme = UiTheme.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = PROCESS_MODE_ALWAYS
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = width
	c.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_title = UiTheme.label("", 42, UiTheme.RUST, UiTheme.title_font)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(_title)
	_money = UiTheme.label("", 26, UiTheme.RUST, UiTheme.bold_font)
	h.add_child(_money)
	_sub = UiTheme.label("", 20, UiTheme.DIM)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sub)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 22)
	v.add_child(_tabs)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size.y = 40
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_list.minimum_size_changed.connect(func() -> void: sc.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, 470.0))
	_desc = UiTheme.label("", 20, UiTheme.INK)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size.y = 56
	v.add_child(_desc)
	_foot = UiTheme.label("", 17, UiTheme.DIM)
	v.add_child(_foot)
	Events.device_changed.connect(func(_p: bool) -> void: _footer())
	refresh()
	_panel.modulate.a = 0.0
	_panel.pivot_offset = Vector2(width * 0.5, 200)
	_panel.scale = Vector2.ONE * 0.96
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.18)


func refresh() -> void:
	var d: Dictionary = build.call(tab)
	_title.text = d.get("title", "")
	_sub.text = d.get("subtitle", "")
	_sub.visible = _sub.text != ""
	_money.text = "%d or" % Game.money if d.get("money", true) else ""
	for c in _tabs.get_children():
		c.queue_free()
	_tabs.visible = tabs.size() > 1
	for i in tabs.size():
		var b := UiTheme.label(tabs[i], 22, UiTheme.RUST if i == tab else UiTheme.DIM, UiTheme.bold_font)
		b.mouse_filter = MOUSE_FILTER_STOP
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				_switch(i))
		_tabs.add_child(b)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows = d.rows
	for i in _rows.size():
		_list.add_child(_make_row(_rows[i], i))
	_desc.text = ""
	_footer()
	if not _rows.is_empty():
		_focus = clampi(_focus, 0, _rows.size() - 1)
		_list.get_child(_focus).grab_focus.call_deferred()


func _make_row(r: Dictionary, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 46
	b.focus_mode = FOCUS_ALL
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	h.offset_left = 14
	h.offset_right = -14
	h.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(h)
	var off: bool = r.get("off", false)
	var l := UiTheme.label(r.text, 22, UiTheme.DIM if off else UiTheme.on_paper(r.get("color", UiTheme.INK)))
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.clip_text = true
	h.add_child(l)
	if r.has("right"):
		var k := UiTheme.label(("‹ %s ›" if r.has("adjust") else "%s") % r.right, 21, UiTheme.DIM if off else UiTheme.on_paper(r.get("rcolor", UiTheme.RUST)), UiTheme.bold_font)
		k.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(k)
	b.focus_entered.connect(func() -> void:
		if _focus != i:
			Sfx.ui("clic", -16.0)
		_focus = i
		_desc.text = r.get("desc", ""))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func() -> void: _activate(r))
	return b


func _activate(r: Dictionary) -> void:
	if r.get("off", false) or not r.has("act"):
		if r.has("adjust"):
			_adjust(r, 1)
			return
		Sfx.ui("tinte", -16.0, 0.6)
		return
	Sfx.ui("clic", -6.0)
	var res: Variant = r.act.call()
	if res is String and res == "close":
		close()
	elif is_inside_tree() and not is_queued_for_deletion():
		refresh()


func _adjust(r: Dictionary, dir: int) -> void:
	r.adjust.call(dir)
	Sfx.ui("clic", -12.0)
	refresh()


func _footer() -> void:
	var p := Controls.pad
	var s := "%s Valider" % ("A" if p else "Entrée")
	if closable:
		s += "     %s Fermer" % ("B" if p else "Échap")
	if tabs.size() > 1:
		s += "     %s Onglets" % ("LB / RB" if p else "Page↑ / Page↓")
	if _rows.any(func(r: Dictionary) -> bool: return r.has("adjust")):
		s += "     ◄ ► Régler"
	_foot.text = s


func _switch(i: int) -> void:
	tab = posmod(i, tabs.size())
	_focus = 0
	Sfx.ui("clic", -8.0)
	refresh()


func close() -> void:
	closed.emit()
	queue_free()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
		if _focus < _rows.size() and _rows[_focus].has("adjust"):
			_adjust(_rows[_focus], 1 if e.is_action_pressed("ui_right") else -1)
			get_viewport().set_input_as_handled()
	elif tabs.size() > 1 and e.is_action_pressed("tab_prev"):
		_switch(tab - 1)
		get_viewport().set_input_as_handled()
	elif tabs.size() > 1 and e.is_action_pressed("tab_next"):
		_switch(tab + 1)
		get_viewport().set_input_as_handled()
	elif closable and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()
