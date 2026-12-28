extends CanvasLayer
## Compteur de performances : F3 pour l'afficher ou le cacher. Ne coûte rien tant qu'il est caché.

var _label: Label
var _frames: Array[float] = []
var _cd := 0.0


func _ready() -> void:
	layer = 100
	visible = false
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo or k.physical_keycode != KEY_F3:
		return
	visible = not visible
	set_process(visible)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)
	if _label == null:
		_label = Label.new()
		_label.position = Vector2(14, 12)
		_label.add_theme_font_size_override("font_size", 15)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 6)
		add_child(_label)


func _process(_d: float) -> void:
	# Durée réelle : `delta` est faussé par l'arrêt sur impact et le ralenti.
	_frames.append(Time.get_ticks_usec() / 1000.0)
	while _frames[-1] - _frames[0] > 2000.0:
		_frames.pop_front()
	_cd -= 1.0
	if _cd > 0.0 or _frames.size() < 3:
		return
	_cd = 15.0
	var worst := 0.0
	for i in range(1, _frames.size()):
		worst = maxf(worst, _frames[i] - _frames[i - 1])
	var avg := (_frames[-1] - _frames[0]) / (_frames.size() - 1)
	var vp := get_viewport().get_viewport_rid()
	var t := "%d i/s   image %.1f ms   pire %.1f ms (2 s)" % [roundi(1000.0 / avg), avg, worst]
	t += "\nGPU %.1f ms   rendu CPU %.1f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()]
	t += "\n%d draw calls   %d k triangles   VRAM %d Mo" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]
	t += "\nqualité %s   %s" % [Settings.QUALITY_NAMES[Settings.quality], RenderingServer.get_video_adapter_name()]
	var cave := get_tree().get_first_node_in_group("grotte_monde") as CaveWorld
	if cave:
		t += "\nchunks %d vus / %d chargés   génération %.1f ms   tâches %d" % [cave.stats.visible, cave.stats.loaded, cave.stats.gen_us / 1000.0, cave.stats.jobs]
	_label.text = t
