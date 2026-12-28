class_name Main
extends Node3D
## Chef d'orchestre : scènes, fondus, pile de menus, pause, arrêt sur impact.

static var current: Main

var scene: Node3D
var hud: Hud
var menus: Array[ListMenu] = []
var playing := false

var _ui: CanvasLayer
var _fade: ColorRect
var _busy := false
var _stop_until := 0
## L'état commun a changé pendant qu'un menu est ouvert : à redessiner.
var _stale := false
var _where := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	current = self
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
	Net.ended.connect(_on_net_ended)
	Net.joined.connect(func() -> void:
		_close_menus()
		_start())
	Net.roster_changed.connect(_on_roster)
	Net.roster_changed.connect(func() -> void: _stale = true)
	Net.player_arrived.connect(func(i: int) -> void: Events.toast.emit("%s a rejoint la partie" % Net.player_name(i), Color(0.7, 1.0, 0.6)))
	Net.player_left.connect(func(_i: int, who: Dictionary) -> void: Events.toast.emit("%s est parti" % who.nom, Color(0.8, 0.8, 0.7)))
	Shared.changed.connect(func(k: String, _p: Array) -> void: _stale = _stale or k != PlaceState.KEY)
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
	p.place(ForgeScene.TITLE[0], ForgeScene.TITLE[1])
	open_menu("titre", {"start": _start})
	_fade_to(0.0, 0.8)


func _start() -> void:
	playing = true
	hud.show_all = true
	hud._money = Game.money
	await _go("forge", func() -> Node3D: return ForgeScene.new())
	hud.headline(Game.world_name, "Jour %d" % Game.day)
	# Parti en pleine descente : le minerai qui restait dans le sac rejoint la réserve.
	if not Game.bank_bag().is_empty():
		Events.toast.emit("Ton sac de la dernière fois est vidé dans la réserve", Color(1, 0.85, 0.5))


func _on_request(where: String, a: Dictionary) -> void:
	if _busy:
		return
	if where == "grotte":
		await _go("grotte:%d" % a.stratum, func() -> Node3D:
			var c := CaveScene.new()
			c.setup(a.stratum)
			return c)
		var d: Dictionary = Db.STRATA[a.stratum]
		hud.headline(d.name, d.sub)
	else:
		var alive: bool = a.get("alive", true)
		var got := Game.bank_bag(1.0 if alive else 0.5)
		await _go("forge", func() -> Node3D: return ForgeScene.new(), 0.45 if alive else 1.2)
		scene.player.place(ForgeScene.CELLAR, ForgeScene.YAW)
		if not alive:
			hud.headline("Remonté par la peau du cou", "La moitié du sac est restée en bas")
		elif got:
			var parts := []
			for k: String in got:
				parts.append("%d %s" % [got[k], Db.item_name(k).to_lower()])
			hud.headline("De retour", ", ".join(parts))
		Game.save_game()


func _on_death() -> void:
	# Le ralenti et la pause sont partagés par tous ceux qui jouent : en solo seulement.
	if not Net.active():
		Engine.time_scale = 0.35
	await get_tree().create_timer(1.6, true, false, true).timeout
	Engine.time_scale = 1.0
	_on_request("forge", {"alive": false})


func _go(place: String, make: Callable, time := 0.35) -> void:
	_busy = true
	if scene and "player" in scene:
		scene.player.freeze(true)
	await _fade_to(1.0, time)
	await Net.enter(place)
	await _swap(make.call())
	PlaceSync.attach(scene, place, scene.player)
	Net.arrived()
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
	get_tree().paused = playing and not Net.active()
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
	if Net.active():
		# Seules nos mains se figent : le monde des autres continue.
		if scene and scene.player:
			scene.player.hands.hold(sec)
		return
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(sec * 1000))
	Engine.time_scale = 0.06


func _on_net_ended(reason: String) -> void:
	if playing:
		await back_to_title()
	elif menus.size() > 1:
		# L'écran d'attente.
		menus[-1].close()
	Events.toast.emit(reason, Color(1, 0.7, 0.5))


func _close_menus() -> void:
	while not menus.is_empty():
		menus.pop_back().close()
	get_tree().paused = false


## Retour à l'écran titre : partie quittée, ou perdue avec l'hôte.
func back_to_title() -> void:
	while _busy:
		await get_tree().process_frame
	_close_menus()
	Engine.time_scale = 1.0
	playing = false
	Net.leave()
	hud.show_all = false
	await _fade_to(1.0, 0.3)
	_title()


## Depuis l'écran titre, vers le monde déjà chargé. `open` : ouvert aux amis tout de suite.
func leave_title(open: bool) -> void:
	_close_menus()
	if open:
		var err := Net.host()
		if err:
			Events.toast.emit(err, Color(1, 0.6, 0.45))
	await _start()
	if open and Net.mode == Net.HOST:
		Events.toast.emit("Partie ouverte. L'adresse est dans Pause › Joueurs", Color(0.7, 1.0, 0.6))


## Quelqu'un change de lieu : on le dit aux autres.
func _on_roster() -> void:
	for i: int in Net.others():
		var w: String = Net.players[i].lieu
		if w and _where.get(i, w) != w and playing:
			var said: String = "%s remonte à la forge" if w == "forge" else "%s descend : " + Db.STRATA[w.get_slice(":", 1).to_int()].name if w.begins_with("grotte") else ""
			if said:
				Events.toast.emit(said % Net.player_name(i), Color(0.85, 0.85, 1.0))
		_where[i] = w


func _process(_d: float) -> void:
	# Partie ouverte aux amis depuis le menu pause : le temps reprend.
	if Net.active() and get_tree().paused:
		get_tree().paused = false
	if not menus.is_empty() and menus[-1].has_meta("lan") and menus[-1].get_meta("lan") != Net.lan.size():
		_stale = true
	if _stale:
		_stale = false
		if not menus.is_empty():
			menus[-1].refresh()
	if _stop_until and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and playing and (scene is ForgeScene or Net.active()):
		Game.save_game()
