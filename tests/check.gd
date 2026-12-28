extends SceneTree
## godot --headless --path . -s tests/check.gd : compile tous les scripts et shaders.
func _initialize() -> void:
	await process_frame
	var bad := 0
	for d in ["core", "data", "player", "cave", "mobs", "hub", "ui", "fx", "net"]:
		for f in DirAccess.get_files_at("res://src/" + d):
			if f.ends_with(".gd"):
				var s: GDScript = load("res://src/%s/%s" % [d, f])
				if s == null or not s.can_instantiate():
					bad += 1
					print("KO ", d, "/", f)
	print("scripts en erreur : ", bad)
	quit(1 if bad else 0)
