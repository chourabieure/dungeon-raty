class_name Main
extends Node3D
## Chef d'orchestre : scènes, fondus, pile de menus, pause, arrêt sur impact.

var scene: Node3D
var hud: Hud
var menus: Array[ListMenu] = []
var playing := false

var _ui: CanvasLayer
var _fade: ColorRect
var _busy := false
var _stop_until := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_ui = CanvasLayer.new()
	add_child(_ui)
	hud = Hud.new()
	_ui.add_child(hud)
	var top := CanvasLayer.new()
	top.layer = 10
	add_child(top)
	_fade = ColorRect.new()
	_fade.color = Color(0.01, 0.008, 0.008, 1)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)
	Events.request_scene.connect(_on_request)
	Events.open_menu.connect(open_menu)
	Events.player_died.connect(_on_death)
	Events.hitstop.connect(_hitstop)
	get_window().focus_exited.connect(func() -> void:
		if playing and scene and menus.is_empty() and DisplayServer.get_name() != "headless":
			open_menu("pause", {"cave": scene is CaveScene}))
	_title()


func _title() -> void:
	await _swap(ForgeScene.new())
	hud.show_all = false
	var p: Player = scene.player
	p.freeze(true)
	p.hands.visible = false
	p.place(Vector3(0.9, 0.35, 1.9), 0.85)
	open_menu("titre", {"start": _start})
	_fade_to(0.0, 0.8)


func _start() -> void:
	playing = true
	hud.show_all = true
	hud._money = Game.money
	await _go(func() -> Node3D: return ForgeScene.new())
	hud.headline("La forge de Raty", "Jour %d" % Game.day)


func _on_request(where: String, a: Dictionary) -> void:
	if _busy:
		return
	if where == "grotte":
		await _go(func() -> Node3D:
			var c := CaveScene.new()
			c.setup(a.stratum)
			return c)
		var d: Dictionary = Db.STRATA[a.stratum]
		hud.headline(d.name, d.sub)
	else:
		var alive: bool = a.get("alive", true)
		var got := Game.bank_bag(1.0 if alive else 0.5)
		await _go(func() -> Node3D: return ForgeScene.new(), 0.45 if alive else 1.2)
		scene.player.place(ForgeScene.CELLAR, 0.0 + PI)
		if not alive:
			hud.headline("Remonté par la peau du cou", "La moitié du sac est restée en bas")
		elif got:
			var parts := []
			for k: String in got:
				parts.append("%d %s" % [got[k], Db.item_name(k).to_lower()])
			hud.headline("De retour", ", ".join(parts))
		Game.save_game()


func _on_death() -> void:
	Engine.time_scale = 0.35
	await get_tree().create_timer(1.6, true, false, true).timeout
	Engine.time_scale = 1.0
	_on_request("forge", {"alive": false})


func _go(make: Callable, time := 0.35) -> void:
	_busy = true
	if scene and "player" in scene:
		scene.player.freeze(true)
	await _fade_to(1.0, time)
	await _swap(make.call())
	await _fade_to(0.0, 0.5)
	_busy = false


func _swap(next: Node3D) -> void:
	if scene:
		hud.player = null
		hud.craft = null
		scene.queue_free()
		scene = null
		await get_tree().process_frame
	scene = next
	next.process_mode = PROCESS_MODE_PAUSABLE
	add_child(next)
	hud.player = next.player
	hud.craft = next.craft if next is ForgeScene else null
	if next is CaveScene:
		# Le fondu reste noir tant que la grotte autour du joueur n'est pas prête.
		await next.world.ready_around
	for i in 3:
		await get_tree().process_frame
	_mouse()


func _fade_to(a: float, t: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", a, t)
	await tw.finished


func open_menu(id: String, a: Dictionary) -> void:
	var m := Menus.open(id, a)
	menus.append(m)
	if menus.size() > 1:
		menus[-2].visible = false
		menus[-2].set_process_input(false)
	_ui.add_child(m)
	get_tree().paused = playing
	if hud.player:
		hud.player.freeze(true)
	_mouse()
	m.closed.connect(func() -> void:
		menus.erase(m)
		if menus.is_empty():
			get_tree().paused = false
			if playing and hud.player and not _busy and not (hud.craft and hud.craft.active()):
				# Une image de délai : la touche qui ferme le menu ne doit pas déclencher d'action.
				await get_tree().process_frame
				if menus.is_empty() and not (hud.craft and hud.craft.active()):
					hud.player.freeze(false)
		else:
			menus[-1].visible = true
			menus[-1].set_process_input(true)
			menus[-1].refresh()
		_mouse())


func _mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if menus.is_empty() and playing else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(e: InputEvent) -> void:
	if not playing or _busy or not menus.is_empty() or (hud.craft and hud.craft.active()):
		return
	if e.is_action_pressed("pause"):
		open_menu("pause", {"cave": scene is CaveScene})
	elif e.is_action_pressed("bag"):
		open_menu("sac", {})


func _hitstop(sec: float) -> void:
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(sec * 1000))
	Engine.time_scale = 0.06


func _process(_d: float) -> void:
	if _stop_until and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and scene is ForgeScene and playing:
		Game.save_game()
