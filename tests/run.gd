extends SceneTree
## Lanceur : godot --headless --fixed-fps 60 --path . -s tests/run.gd -- <nom>
## Les tests sont chargés après les autoloads, sinon Game/Events/Db sont inconnus à la compilation.
func _initialize() -> void:
	await process_frame
	var s: GDScript = load("res://tests/%s.gd" % OS.get_cmdline_user_args()[0])
	if s == null or not s.can_instantiate():
		quit(1)
		return
	var n: Node = s.new()
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(n)
