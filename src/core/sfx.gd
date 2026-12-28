extends Node
## Lecteur de sons avec réserve de voix : aucun nœud créé en cours de jeu.
## Les fichiers assets/audio/<nom>.wav sont chargés à la demande ; un son absent est ignoré.

const VOICES_3D := 20
const VOICES_2D := 10

var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _cache := {}
var _loops := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus(1)
	AudioServer.set_bus_name(1, "Grotte")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.75
	rev.damping = 0.55
	rev.wet = 0.22
	AudioServer.add_bus_effect(1, rev)
	AudioServer.add_bus(2)
	AudioServer.set_bus_name(2, "Musique")
	for i in VOICES_3D:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 32.0
		p.unit_size = 5.0
		p.bus = "Grotte"
		add_child(p)
		_p3.append(p)
	for i in VOICES_2D:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_p2.append(p)


func stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := "res://assets/audio/%s.wav" % id
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]


func at(id: String, pos: Vector3, db := 0.0, pitch := 1.0, vary := 0.08) -> void:
	var s := stream(id)
	if s == null:
		return
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % VOICES_3D
	p.stream = s
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.play()


func ui(id: String, db := 0.0, pitch := 1.0, vary := 0.04) -> void:
	var s := stream(id)
	if s == null:
		return
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % VOICES_2D
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.play()


## Ambiances en boucle, avec fondu. Un seul son par canal ("musique", "ambiance"…). id vide = silence.
func loop(channel: String, id: String, db := -8.0) -> void:
	var cur: AudioStreamPlayer = _loops.get(channel)
	if cur and cur.get_meta("id") == id:
		return
	if cur:
		var t := create_tween()
		t.tween_property(cur, "volume_db", -60.0, 1.2)
		t.tween_callback(cur.queue_free)
		_loops.erase(channel)
	var s := stream(id) if id else null
	if s == null:
		return
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Musique"
	p.volume_db = -60.0
	p.set_meta("id", id)
	add_child(p)
	p.play()
	create_tween().tween_property(p, "volume_db", db, 2.0)
	_loops[channel] = p
