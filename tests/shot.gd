extends SceneTree
## Captures : godot --path . -s tests/shot.gd -- --quality=2 grotte 0 sortie.png [salle] [regarde]
## Construit une vraie scène de jeu, laisse passer quelques images, enregistre.
func _initialize() -> void:
	await process_frame
	root.get_node("Game").persist = false
	var a := Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return not x.begins_with("--"))
	var res: GDScript = load("res://tests/shots/%s.gd" % a[0])
	if res == null or not res.can_instantiate():
		quit(1)
		return
	var script: Variant = res.new()
	await script.run(self, a.slice(1))
	quit()
