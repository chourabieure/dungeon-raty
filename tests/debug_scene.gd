extends SceneTree
func _initialize() -> void:
	await process_frame
	root.get_node("Game").persist = false
	root.get_node("Game").seed_base = 42
	var s: Variant = load("res://src/cave/cave_scene.gd").new()
	s.setup(0)
	root.add_child(s)
	for i in 400:
		OS.delay_msec(12)
		await process_frame
		if i % 30 == 0:
			print(i, " pl ", s.player.global_position, " head ", s.player.head.global_position, " v ", s.player.velocity, " floor ", s.player.is_on_floor(), " chunks ", s.world.chunks.size(), " q ", s.world._queue.size(), " vis ", s.world.stats.visible, " focus ", s.world._focus_chunk)
	quit()
